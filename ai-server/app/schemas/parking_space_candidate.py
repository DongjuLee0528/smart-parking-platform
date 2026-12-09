from typing import Literal

from pydantic import BaseModel, Field


class NormalizedPoint(BaseModel):
    x: float = Field(ge=0, le=1)
    y: float = Field(ge=0, le=1)


class ParkingSpaceCandidate(BaseModel):
    kind: Literal["LINE"] = "LINE"
    points: tuple[NormalizedPoint, NormalizedPoint]


class ParkingSpaceCandidateResult(BaseModel):
    width: int
    height: int
    candidates: list[ParkingSpaceCandidate]
