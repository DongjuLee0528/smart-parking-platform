package com.smartparking.camera.dto.response;

import com.smartparking.camera.domain.CameraReferenceImage;
import java.time.Instant;
import java.util.UUID;

public record CameraReferenceImageResponse(UUID id, UUID cameraId, long configVersion,
                                           int width, int height, Instant capturedAt) {
    public static CameraReferenceImageResponse from(CameraReferenceImage image) {
        return new CameraReferenceImageResponse(image.getId(), image.getCameraId(), image.getConfigVersion(),
            image.getWidth(), image.getHeight(), image.getCapturedAt());
    }
}
