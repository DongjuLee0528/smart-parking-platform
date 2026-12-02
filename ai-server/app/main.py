from fastapi import FastAPI

from app.api.health import router as health_router
from app.api.inference import router as inference_router
from app.core.settings import Settings
from app.rtsp.stream_client import RtspStreamClient


def create_app(settings: Settings | None = None) -> FastAPI:
    app = FastAPI(title="Smart Parking AI Server", version="0.1.0")
    app.state.settings = settings or Settings()
    app.state.camera_probe = RtspStreamClient()
    app.include_router(health_router)
    app.include_router(inference_router)
    return app


app = create_app()
