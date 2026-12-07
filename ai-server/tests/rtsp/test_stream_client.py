from unittest.mock import Mock, patch

import numpy as np

from app.rtsp.stream_client import RtspStreamClient


def test_rtsp_stream_client_imports() -> None:
    assert RtspStreamClient is not None


def test_probe_reads_one_frame_and_releases_capture() -> None:
    capture = Mock()
    capture.isOpened.return_value = True
    capture.read.return_value = True, np.zeros((1080, 1920, 3), dtype=np.uint8)
    with patch("app.rtsp.stream_client.cv2.VideoCapture", return_value=capture):
        result = RtspStreamClient().probe("rtsp://example.test/stream")
    assert result is not None
    assert result[:2] == (1920, 1080)
    capture.read.assert_called_once()
    capture.release.assert_called_once()


def test_capture_encodes_one_frame_and_releases_capture() -> None:
    capture = Mock()
    capture.isOpened.return_value = True
    capture.read.return_value = True, np.zeros((16, 32, 3), dtype=np.uint8)
    with patch("app.rtsp.stream_client.cv2.VideoCapture", return_value=capture):
        result = RtspStreamClient().capture_jpeg("rtsp://example.test/stream")
    assert result is not None
    assert result[0].startswith(b"\xff\xd8\xff")
    assert result[1:3] == (32, 16)
    capture.read.assert_called_once()
    capture.release.assert_called_once()
