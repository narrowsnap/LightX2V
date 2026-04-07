import asyncio
import base64
import math
import time
from urllib.parse import quote

from fastapi import APIRouter, HTTPException, Request
from loguru import logger

from .deps import ensure_inference_ready, get_services
from ..config import server_config
from ..schema import ImageTaskRequest, OpenAIImageData, OpenAIImageGenerationRequest, OpenAIImageGenerationResponse
from ..task_manager import TaskStatus, task_manager

router = APIRouter()


def _get_public_base_url(request: Request) -> str:
    if server_config.public_base_url:
        return server_config.public_base_url
    return str(request.base_url).rstrip("/")


def _normalize_size_to_aspect_ratio(size: str) -> str:
    normalized = size.lower().strip()
    if "x" not in normalized:
        raise HTTPException(status_code=400, detail=f"Invalid size: {size}")

    width_str, height_str = normalized.split("x", 1)
    try:
        width = int(width_str)
        height = int(height_str)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=f"Invalid size: {size}") from exc

    if width <= 0 or height <= 0:
        raise HTTPException(status_code=400, detail=f"Invalid size: {size}")

    gcd = math.gcd(width, height)
    return f"{width // gcd}:{height // gcd}"


async def _wait_for_image_task_result(task_id: str, timeout_seconds: int, poll_interval_seconds: float = 0.5) -> str:
    start_time = time.monotonic()
    while True:
        task_status = task_manager.get_task_status(task_id)
        if not task_status:
            raise HTTPException(status_code=500, detail=f"Task status not found: {task_id}")

        status = task_status.get("status")
        if status == TaskStatus.COMPLETED.value:
            save_result_path = task_status.get("save_result_path")
            if not save_result_path:
                raise HTTPException(status_code=500, detail=f"Task completed but no result path found: {task_id}")
            return save_result_path

        if status == TaskStatus.FAILED.value:
            raise HTTPException(status_code=500, detail=task_status.get("error", "Task failed"))

        if status == TaskStatus.CANCELLED.value:
            raise HTTPException(status_code=409, detail=task_status.get("error", "Task cancelled"))

        if (time.monotonic() - start_time) > timeout_seconds:
            task_manager.cancel_task(task_id)
            raise HTTPException(status_code=504, detail=f"Task {task_id} timed out after {timeout_seconds} seconds")

        await asyncio.sleep(poll_interval_seconds)


async def _watch_client_disconnect(request: Request, task_id: str, poll_interval_seconds: float = 0.2) -> bool:
    while True:
        if await request.is_disconnected():
            task_manager.cancel_task(task_id)
            logger.info(f"Client disconnected, task {task_id} cancelled")
            return True
        await asyncio.sleep(poll_interval_seconds)


@router.post("/generations", response_model=OpenAIImageGenerationResponse)
async def create_openai_image_generation(request: Request, message: OpenAIImageGenerationRequest):
    services = get_services()
    assert services.file_service is not None, "File service is not initialized"

    if message.n != 1:
        raise HTTPException(status_code=400, detail="Only n=1 is supported currently")

    if message.timeout_seconds <= 0:
        raise HTTPException(status_code=400, detail="timeout_seconds must be > 0")

    try:
        ensure_inference_ready()
    except RuntimeError as e:
        raise HTTPException(status_code=503, detail=str(e))

    aspect_ratio = _normalize_size_to_aspect_ratio(message.size)
    image_request = ImageTaskRequest(
        prompt=message.prompt,
        negative_prompt=message.negative_prompt,
        infer_steps=message.infer_steps,
        seed=message.seed,
        aspect_ratio=aspect_ratio,
    )

    task_id = None
    try:
        task_id = task_manager.create_task(image_request)
        image_request.task_id = task_id

        wait_task = asyncio.create_task(_wait_for_image_task_result(task_id, message.timeout_seconds))
        disconnect_task = asyncio.create_task(_watch_client_disconnect(request, task_id))

        done, pending = await asyncio.wait({wait_task, disconnect_task}, return_when=asyncio.FIRST_COMPLETED)
        for pending_task in pending:
            pending_task.cancel()
        await asyncio.gather(*pending, return_exceptions=True)

        if disconnect_task in done and disconnect_task.result():
            if not wait_task.done():
                wait_task.cancel()
                await asyncio.gather(wait_task, return_exceptions=True)
            raise HTTPException(status_code=499, detail=f"Client disconnected, task {task_id} cancelled")

        save_result_name = wait_task.result()
        output_path = services.file_service.get_output_path(save_result_name)
        if not output_path.exists():
            raise HTTPException(status_code=500, detail=f"Generated file not found: {output_path}")

        if message.response_format == "b64_json":
            with open(output_path, "rb") as f:
                image_base64 = base64.b64encode(f.read()).decode("utf-8")
            data = [OpenAIImageData(b64_json=image_base64, revised_prompt=message.prompt)]
        else:
            relative_path = quote(output_path.name)
            image_url = _get_public_base_url(request) + f"/v1/files/download/{relative_path}"
            data = [OpenAIImageData(url=image_url, revised_prompt=message.prompt)]

        return OpenAIImageGenerationResponse(created=int(time.time()), data=data)

    except HTTPException:
        raise
    except RuntimeError as e:
        raise HTTPException(status_code=503, detail=str(e))
    except Exception as e:
        logger.error(f"Failed to create OpenAI-compatible image task: {e}")
        raise HTTPException(status_code=500, detail=str(e))
