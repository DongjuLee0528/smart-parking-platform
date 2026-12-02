import os
import re
import secrets

from dotenv import dotenv_values
from fastapi import APIRouter, Depends, Header, HTTPException, Request
from pydantic import BaseModel

router = APIRouter(prefix="/internal/v1")


class CameraProbeRequest(BaseModel):
    streamKeyRef: str


class CameraProbeResponse(BaseModel):
    connected: bool
    width: int | None = None
    height: int | None = None
    lastFrameAt: str | None = None


def authorized(request: Request, authorization: str | None = Header(default=None)) -> None:
    token = request.app.state.settings.camera_probe_token
    supplied = authorization.removeprefix("Bearer ") if authorization else ""
    if (not token or not authorization or not authorization.startswith("Bearer ")
            or not secrets.compare_digest(supplied, token)):
        raise HTTPException(status_code=401, detail="Unauthorized")


@router.post("/cameras/probe", response_model=CameraProbeResponse,
             dependencies=[Depends(authorized)])
def probe_camera(payload: CameraProbeRequest, request: Request) -> CameraProbeResponse:
    if not re.fullmatch(r"[A-Z][A-Z0-9_]{0,127}", payload.streamKeyRef):
        raise HTTPException(status_code=422, detail="Invalid camera reference")
    url = (os.environ.get(payload.streamKeyRef)
           or dotenv_values(".env").get(payload.streamKeyRef) or "")
    if not url.startswith("rtsp://") and not url.startswith("rtsps://"):
        return CameraProbeResponse(connected=False)
    result = request.app.state.camera_probe.probe(url)
    if result is None:
        return CameraProbeResponse(connected=False)
    width, height, captured_at = result
    return CameraProbeResponse(connected=True, width=width, height=height,
                               lastFrameAt=captured_at.isoformat())
