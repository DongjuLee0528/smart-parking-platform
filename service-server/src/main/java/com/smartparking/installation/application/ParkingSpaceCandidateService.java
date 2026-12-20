package com.smartparking.installation.application;

import com.smartparking.aiintegration.infrastructure.AiParkingSpaceCandidateClient;
import com.smartparking.camera.application.CameraException;
import com.smartparking.camera.infrastructure.CameraReferenceImageRepository;
import com.smartparking.camera.infrastructure.CameraRepository;
import com.smartparking.global.error.ErrorCode;
import com.smartparking.installation.dto.response.ParkingSpaceCandidateResponse;
import java.util.UUID;
import org.springframework.stereotype.Service;

@Service
public class ParkingSpaceCandidateService {
    private final CameraRepository cameras;
    private final CameraReferenceImageRepository images;
    private final AiParkingSpaceCandidateClient client;

    public ParkingSpaceCandidateService(CameraRepository cameras, CameraReferenceImageRepository images,
                                        AiParkingSpaceCandidateClient client) {
        this.cameras = cameras;
        this.images = images;
        this.client = client;
    }

    public ParkingSpaceCandidateResponse generate(UUID cameraId, UUID imageId) {
        var camera = cameras.findById(cameraId).orElseThrow(() ->
            new CameraException(ErrorCode.CAMERA_NOT_FOUND, "Camera not found"));
        var image = images.findByIdAndCameraId(imageId, cameraId).orElseThrow(() ->
            new CameraException(ErrorCode.CAMERA_REFERENCE_IMAGE_NOT_FOUND, "Reference image not found"));
        if (image.getConfigVersion() != camera.getConfigVersion()) {
            throw new CameraException(ErrorCode.VERSION_CONFLICT,
                "Reference image belongs to an earlier camera configuration");
        }
        var result = client.generate(image.getContent(), image.getWidth(), image.getHeight());
        return new ParkingSpaceCandidateResponse(cameraId, imageId, result.width(), result.height(),
            result.candidates());
    }
}
