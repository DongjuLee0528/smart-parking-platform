import os
import re
import secrets

from dotenv import dotenv_values
from fastapi import APIRouter, Depends, Header, HTTPException, Request, Response
from pydantic import BaseModel

from app.parking_space_candidate.generator import ParkingSpaceCandidateGenerator
from app.schemas.parking_space_candidate import ParkingSpaceCandidateResult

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
    url = camera_url(payload.streamKeyRef)
    if not url.startswith("rtsp://") and not url.startswith("rtsps://"):
        return CameraProbeResponse(connected=False)
    result = request.app.state.camera_probe.probe(url)
    if result is None:
        return CameraProbeResponse(connected=False)
    width, height, captured_at = result
    return CameraProbeResponse(connected=True, width=width, height=height,
                               lastFrameAt=captured_at.isoformat())


@router.post("/cameras/capture", dependencies=[Depends(authorized)])
def capture_camera(payload: CameraProbeRequest, request: Request) -> Response:
    url = camera_url(payload.streamKeyRef)
    if not url:
        raise HTTPException(status_code=503, detail="Camera stream unavailable")
    result = request.app.state.camera_probe.capture_jpeg(url)
    if result is None:
        raise HTTPException(status_code=503, detail="Camera stream unavailable")
    jpeg, width, height, captured_at = result
    return Response(jpeg, media_type="image/jpeg", headers={
        "X-Image-Width": str(width), "X-Image-Height": str(height),
        "X-Captured-At": captured_at.isoformat(), "Cache-Control": "no-store",
    })


def camera_url(stream_key_ref: str) -> str:
    if not re.fullmatch(r"[A-Z][A-Z0-9_]{0,127}", stream_key_ref):
        raise HTTPException(status_code=422, detail="Invalid camera reference")
    url = os.environ.get(stream_key_ref) or dotenv_values(".env").get(stream_key_ref) or ""
    return url if url.startswith(("rtsp://", "rtsps://")) else ""


@router.post("/parking-space-candidates/generate", response_model=ParkingSpaceCandidateResult,
             dependencies=[Depends(authorized)])
async def generate_parking_space_candidates(request: Request) -> ParkingSpaceCandidateResult:
    if request.headers.get("content-type", "").split(";", 1)[0].strip().lower() != "image/jpeg":
        raise HTTPException(status_code=415, detail="JPEG reference image required")
    image = bytearray()
    async for chunk in request.stream():
        if len(image) + len(chunk) > 5 * 1024 * 1024:
            raise HTTPException(status_code=413, detail="Reference image too large")
        image.extend(chunk)
    try:
        return ParkingSpaceCandidateGenerator().generate(bytes(image))
    except ValueError as exception:
        raise HTTPException(status_code=422, detail=str(exception)) from exception
