from datetime import UTC, datetime
from unittest.mock import Mock

from fastapi.testclient import TestClient

from app.core.settings import Settings
from app.main import create_app


def test_probe_requires_internal_token(monkeypatch) -> None:
    app = create_app(Settings(camera_probe_token="test-only-token"))
    client = TestClient(app)
    payload = {"streamKeyRef": "CAMERA_ENTRANCE_RTSP"}
    assert client.post("/internal/v1/cameras/probe", json=payload).status_code == 401
    assert client.post("/internal/v1/cameras/probe", json=payload,
                       headers={"Authorization": "Bearer wrong"}).status_code == 401
    monkeypatch.setenv("CAMERA_ENTRANCE_RTSP", "rtsp://example.test/stream")
    app.state.camera_probe = Mock()
    assert client.post("/internal/v1/cameras/probe", json={"streamKeyRef": "rtsp://example.test"},
                       headers={"Authorization": "Bearer test-only-token"}).status_code == 422
    app.state.camera_probe.probe.assert_not_called()


def test_probe_reads_frame_from_configured_reference(monkeypatch) -> None:
    monkeypatch.setenv("CAMERA_ENTRANCE_RTSP", "rtsp://example.test/stream")
    app = create_app(Settings(camera_probe_token="test-only-token"))
    app.state.camera_probe = Mock()
    captured = datetime(2026, 12, 1, tzinfo=UTC)
    app.state.camera_probe.probe.return_value = (1920, 1080, captured)
    response = TestClient(app).post("/internal/v1/cameras/probe",
        json={"streamKeyRef": "CAMERA_ENTRANCE_RTSP"},
        headers={"Authorization": "Bearer test-only-token"})
    assert response.status_code == 200
    assert response.json() == {"connected": True, "width": 1920, "height": 1080,
                               "lastFrameAt": captured.isoformat()}
    app.state.camera_probe.probe.assert_called_once_with("rtsp://example.test/stream")


def test_probe_without_configured_stream_is_offline(monkeypatch) -> None:
    monkeypatch.delenv("CAMERA_ENTRANCE_RTSP", raising=False)
    app = create_app(Settings(camera_probe_token="test-only-token"))
    app.state.camera_probe = Mock()
    response = TestClient(app).post("/internal/v1/cameras/probe",
        json={"streamKeyRef": "CAMERA_ENTRANCE_RTSP"},
        headers={"Authorization": "Bearer test-only-token"})
    assert response.status_code == 200
    assert response.json() == {"connected": False, "width": None, "height": None,
                               "lastFrameAt": None}
    app.state.camera_probe.probe.assert_not_called()


def test_probe_reads_local_env_file(monkeypatch, tmp_path) -> None:
    monkeypatch.delenv("CAMERA_ENTRANCE_RTSP", raising=False)
    monkeypatch.chdir(tmp_path)
    (tmp_path / ".env").write_text("CAMERA_ENTRANCE_RTSP=rtsp://example.test/stream\n")
    app = create_app(Settings(camera_probe_token="test-only-token"))
    app.state.camera_probe = Mock()
    app.state.camera_probe.probe.return_value = None
    response = TestClient(app).post("/internal/v1/cameras/probe",
        json={"streamKeyRef": "CAMERA_ENTRANCE_RTSP"},
        headers={"Authorization": "Bearer test-only-token"})
    assert response.status_code == 200
    app.state.camera_probe.probe.assert_called_once_with("rtsp://example.test/stream")


def test_capture_requires_token_and_returns_jpeg(monkeypatch) -> None:
    monkeypatch.setenv("CAMERA_ENTRANCE_RTSP", "rtsp://example.test/stream")
    app = create_app(Settings(camera_probe_token="test-only-token"))
    app.state.camera_probe = Mock()
    captured = datetime(2026, 12, 1, tzinfo=UTC)
    app.state.camera_probe.capture_jpeg.return_value = (b"\xff\xd8\xff\xd9", 32, 16, captured)
    client = TestClient(app)
    path = "/internal/v1/cameras/capture"
    payload = {"streamKeyRef": "CAMERA_ENTRANCE_RTSP"}
    assert client.post(path, json=payload).status_code == 401
    response = client.post(path, json=payload,
                           headers={"Authorization": "Bearer test-only-token"})
    assert response.status_code == 200
    assert response.content == b"\xff\xd8\xff\xd9"
    assert response.headers["content-type"] == "image/jpeg"
    assert response.headers["x-image-width"] == "32"
    assert response.headers["x-captured-at"] == captured.isoformat()
    app.state.camera_probe.capture_jpeg.assert_called_once_with("rtsp://example.test/stream")


def test_capture_without_frame_reports_unavailable(monkeypatch) -> None:
    monkeypatch.delenv("CAMERA_ENTRANCE_RTSP", raising=False)
    app = create_app(Settings(camera_probe_token="test-only-token"))
    response = TestClient(app).post("/internal/v1/cameras/capture",
        json={"streamKeyRef": "CAMERA_ENTRANCE_RTSP"},
        headers={"Authorization": "Bearer test-only-token"})
    assert response.status_code == 503
    assert "rtsp" not in response.text.lower()
