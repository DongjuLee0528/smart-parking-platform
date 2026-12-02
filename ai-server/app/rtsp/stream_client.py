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
