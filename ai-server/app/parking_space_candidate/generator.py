import cv2
import numpy as np

from app.schemas.parking_space_candidate import (
    NormalizedPoint,
    ParkingSpaceCandidate,
    ParkingSpaceCandidateResult,
)


class ParkingSpaceCandidateGenerator:
    def generate(self, jpeg: bytes) -> ParkingSpaceCandidateResult:
        if len(jpeg) < 4 or len(jpeg) > 5 * 1024 * 1024 or not jpeg.startswith(b"\xff\xd8") \
                or not jpeg.endswith(b"\xff\xd9"):
            raise ValueError("Invalid reference image")
        image = cv2.imdecode(np.frombuffer(jpeg, dtype=np.uint8), cv2.IMREAD_COLOR)
        if image is None:
            raise ValueError("Invalid reference image")
        height, width = image.shape[:2]
        if width < 1 or height < 1 or width * height > 16_000_000:
            raise ValueError("Invalid reference image dimensions")

        scale = min(1.0, 1280 / max(width, height))
        if scale < 1:
            image = cv2.resize(image, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)
        scan_height, scan_width = image.shape[:2]
        hsv = cv2.cvtColor(image, cv2.COLOR_BGR2HSV)
        white = cv2.inRange(hsv, np.array((0, 0, 160), dtype=np.uint8),
                            np.array((179, 80, 255), dtype=np.uint8))
        yellow = cv2.inRange(hsv, np.array((15, 70, 120), dtype=np.uint8),
                             np.array((40, 255, 255), dtype=np.uint8))
        markings = cv2.bitwise_or(white, yellow)
        lines = cv2.HoughLinesP(markings, 1, np.pi / 180, threshold=50,
                                minLineLength=max(24, min(scan_width, scan_height) // 8),
                                maxLineGap=20)
        candidates: list[ParkingSpaceCandidate] = []
        if lines is not None:
            segments = sorted(np.asarray(lines).reshape(-1, 4).tolist(),
                              key=lambda line: -((line[2] - line[0]) ** 2 +
                                                (line[3] - line[1]) ** 2))
            for x1, y1, x2, y2 in segments:
                points = (NormalizedPoint(x=float(x1) / scan_width,
                                          y=float(y1) / scan_height),
                          NormalizedPoint(x=float(x2) / scan_width,
                                          y=float(y2) / scan_height))
                if self._duplicate(points, candidates):
                    continue
                candidates.append(ParkingSpaceCandidate(points=points))
                if len(candidates) == 100:
                    break
        return ParkingSpaceCandidateResult(width=width, height=height, candidates=candidates)

    @staticmethod
    def _duplicate(points: tuple[NormalizedPoint, NormalizedPoint],
                   candidates: list[ParkingSpaceCandidate]) -> bool:
        def near(a: NormalizedPoint, b: NormalizedPoint) -> bool:
            return (a.x - b.x) ** 2 + (a.y - b.y) ** 2 < 0.03 ** 2

        return any((near(points[0], candidate.points[0]) and
                    near(points[1], candidate.points[1])) or
                   (near(points[0], candidate.points[1]) and
                    near(points[1], candidate.points[0])) for candidate in candidates)
