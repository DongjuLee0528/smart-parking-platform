package com.smartparking.camera.dto.response;

import java.time.Instant;
import java.util.UUID;

public record CameraHealthResponse(UUID cameraId, boolean connected, Integer width, Integer height,
                                   Instant lastFrameAt) {
}
