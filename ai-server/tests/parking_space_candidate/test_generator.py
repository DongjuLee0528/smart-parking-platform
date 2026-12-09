import cv2
import numpy as np
import pytest

from app.parking_space_candidate.generator import ParkingSpaceCandidateGenerator


def jpeg_with_marking() -> bytes:
    image = np.full((400, 600, 3), 30, dtype=np.uint8)
    cv2.line(image, (100, 50), (100, 350), (255, 255, 255), 8)
    encoded, jpeg = cv2.imencode(".jpg", image)
    assert encoded
    return jpeg.tobytes()


def test_generator_finds_reviewable_line_in_reference_image() -> None:
    result = ParkingSpaceCandidateGenerator().generate(jpeg_with_marking())
    assert result.width == 600
    assert result.height == 400
    assert result.candidates
    assert all(candidate.kind == "LINE" for candidate in result.candidates)
    assert all(0 <= point.x <= 1 and 0 <= point.y <= 1
               for candidate in result.candidates for point in candidate.points)
    assert any(abs(candidate.points[0].x - 100 / 600) < 0.04 and
               abs(candidate.points[1].x - 100 / 600) < 0.04
               for candidate in result.candidates)


def test_generator_returns_no_candidates_for_unmarked_image() -> None:
    image = np.zeros((400, 600, 3), dtype=np.uint8)
    encoded, jpeg = cv2.imencode(".jpg", image)
    assert encoded
    assert ParkingSpaceCandidateGenerator().generate(jpeg.tobytes()).candidates == []


def test_generator_rejects_invalid_image() -> None:
    with pytest.raises(ValueError, match="Invalid reference image"):
        ParkingSpaceCandidateGenerator().generate(b"not a jpeg")
    encoded, png = cv2.imencode(".png", np.zeros((20, 20, 3), dtype=np.uint8))
    assert encoded
    with pytest.raises(ValueError, match="Invalid reference image"):
        ParkingSpaceCandidateGenerator().generate(png.tobytes())
