from fastapi.testclient import TestClient

from app.core.settings import Settings
from app.main import create_app
from tests.parking_space_candidate.test_generator import jpeg_with_marking


def test_generate_requires_internal_token() -> None:
    client = TestClient(create_app(Settings(camera_probe_token="test-only-token")))
    response = client.post("/internal/v1/parking-space-candidates/generate",
                           content=jpeg_with_marking(),
                           headers={"Content-Type": "image/jpeg"})
    assert response.status_code == 401


def test_generate_returns_normalized_line_candidates() -> None:
    client = TestClient(create_app(Settings(camera_probe_token="test-only-token")))
    response = client.post("/internal/v1/parking-space-candidates/generate",
                           content=jpeg_with_marking(), headers={
                               "Content-Type": "image/jpeg",
                               "Authorization": "Bearer test-only-token",
                           })
    assert response.status_code == 200
    assert response.json()["candidates"]
    assert response.json()["candidates"][0]["kind"] == "LINE"


def test_generate_rejects_invalid_type_and_image() -> None:
    client = TestClient(create_app(Settings(camera_probe_token="test-only-token")))
    path = "/internal/v1/parking-space-candidates/generate"
    headers = {"Authorization": "Bearer test-only-token"}
    assert client.post(path, content=b"bad", headers=headers).status_code == 415
    assert client.post(path, content=b"bad", headers={**headers,
        "Content-Type": "image/jpeg"}).status_code == 422
    assert client.post(path, content=b"x" * (5 * 1024 * 1024 + 1), headers={**headers,
        "Content-Type": "image/jpeg"}).status_code == 413
