from pathlib import Path
from typing import TYPE_CHECKING, Optional
from urllib.parse import urlparse

import httpx
from loguru import logger

if TYPE_CHECKING:
    from ..services.file_service import FileService
    from ..services.generation.image import ImageGenerationService
    from ..services.generation.video import VideoGenerationService
    from ..services.inference.service import DistributedInferenceService


class ServiceContainer:
    _instance: Optional["ServiceContainer"] = None

    def __init__(self):
        self.file_service: Optional["FileService"] = None
        self.inference_service: Optional["DistributedInferenceService"] = None
        self.video_service: Optional["VideoGenerationService"] = None
        self.image_service: Optional["ImageGenerationService"] = None
        self.max_queue_size: int = 10

    @classmethod
    def get_instance(cls) -> "ServiceContainer":
        if cls._instance is None:
            cls._instance = cls()
        return cls._instance

    def initialize(self, cache_dir: Path, inference_service: "DistributedInferenceService", max_queue_size: int = 10):
        from ..services.file_service import FileService

        self.file_service = FileService(cache_dir)
        self.inference_service = inference_service
        self.video_service = None
        self.image_service = None
        self.max_queue_size = max_queue_size

    def get_video_service(self) -> "VideoGenerationService":
        if self.video_service is None:
            assert self.file_service is not None, "File service is not initialized"
            assert self.inference_service is not None, "Inference service is not initialized"
            from ..services.generation.video import VideoGenerationService

            self.video_service = VideoGenerationService(self.file_service, self.inference_service)
        return self.video_service

    def get_image_service(self) -> "ImageGenerationService":
        if self.image_service is None:
            assert self.file_service is not None, "File service is not initialized"
            assert self.inference_service is not None, "Inference service is not initialized"
            from ..services.generation.image import ImageGenerationService

            self.image_service = ImageGenerationService(self.file_service, self.inference_service)
        return self.image_service


def get_services() -> ServiceContainer:
    return ServiceContainer.get_instance()


def ensure_inference_ready() -> None:
    services = get_services()
    inference_service = services.inference_service
    if inference_service is None:
        raise RuntimeError("Inference service is not initialized")

    status = inference_service.get_status()
    if not status["is_ready"]:
        detail = "Inference service is still initializing"
        if status["status"] == "failed" and status["error"]:
            detail = status["error"]
        raise RuntimeError(detail)


async def validate_url_async(url: str) -> bool:
    if not url or not url.startswith("http"):
        return True

    try:
        parsed_url = urlparse(url)
        if not parsed_url.scheme or not parsed_url.netloc:
            return False

        timeout = httpx.Timeout(connect=5.0, read=5.0, write=5.0, pool=5.0)
        async with httpx.AsyncClient(verify=False, timeout=timeout) as client:
            response = await client.head(url, follow_redirects=True)
            return response.status_code < 400
    except Exception as e:
        logger.warning(f"URL validation failed for {url}: {str(e)}")
        return False
