from datetime import UTC, datetime

import cv2


class RtspStreamClient:
    def probe(self, url: str) -> tuple[int, int, datetime] | None:
        capture = None
        try:
            capture = cv2.VideoCapture(url, cv2.CAP_FFMPEG, [
                cv2.CAP_PROP_OPEN_TIMEOUT_MSEC, 5000,
                cv2.CAP_PROP_READ_TIMEOUT_MSEC, 5000,
            ])
            if not capture.isOpened():
                return None
            ok, frame = capture.read()
            if not ok or frame is None:
                return None
            height, width = frame.shape[:2]
            if width < 1 or height < 1:
                return None
            return width, height, datetime.now(UTC)
        except cv2.error:
            return None
        finally:
            if capture is not None:
                capture.release()

    def capture_jpeg(self, url: str) -> tuple[bytes, int, int, datetime] | None:
        capture = None
        try:
            capture = cv2.VideoCapture(url, cv2.CAP_FFMPEG, [
                cv2.CAP_PROP_OPEN_TIMEOUT_MSEC, 5000,
                cv2.CAP_PROP_READ_TIMEOUT_MSEC, 5000,
            ])
            if not capture.isOpened():
                return None
            ok, frame = capture.read()
            if not ok or frame is None:
                return None
            captured_at = datetime.now(UTC)
            height, width = frame.shape[:2]
            if width < 1 or height < 1 or width * height > 16_000_000:
                return None
            encoded, jpeg = cv2.imencode(".jpg", frame)
            if not encoded or len(jpeg) > 5 * 1024 * 1024:
                return None
            return jpeg.tobytes(), width, height, captured_at
        except cv2.error:
            return None
        finally:
            if capture is not None:
                capture.release()
