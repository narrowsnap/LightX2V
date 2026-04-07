from fastapi import APIRouter

from ..task_manager import task_manager
from .deps import get_services

router = APIRouter()


@router.get("/status")
async def get_service_status():
    services = get_services()
    inference_status = None
    if services.inference_service is not None:
        inference_status = services.inference_service.get_status()

    return {
        **task_manager.get_service_status(),
        "inference_status": inference_status,
    }


@router.get("/metadata")
async def get_service_metadata():
    services = get_services()
    assert services.inference_service is not None, "Inference service is not initialized"
    return services.inference_service.server_metadata()
