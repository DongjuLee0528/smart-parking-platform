package com.smartparking.camera.application;

import com.smartparking.aiintegration.infrastructure.AiCameraProbeClient;
import com.smartparking.audit.domain.AuditLog;
import com.smartparking.audit.infrastructure.AuditLogRepository;
import com.smartparking.camera.domain.CameraReferenceImage;
import com.smartparking.camera.dto.response.CameraReferenceImagePage;
import com.smartparking.camera.dto.response.CameraReferenceImageResponse;
import com.smartparking.camera.infrastructure.CameraReferenceImageRepository;
import com.smartparking.camera.infrastructure.CameraRepository;
import com.smartparking.global.error.ErrorCode;
import java.util.UUID;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional(readOnly = true)
public class CameraReferenceImageService {
    private final CameraRepository cameras;
    private final CameraReferenceImageRepository images;
    private final AiCameraProbeClient client;
    private final AuditLogRepository audits;

    public CameraReferenceImageService(CameraRepository cameras, CameraReferenceImageRepository images,
                                       AiCameraProbeClient client, AuditLogRepository audits) {
        this.cameras = cameras;
        this.images = images;
        this.client = client;
        this.audits = audits;
    }

    @Transactional
    public CameraReferenceImageResponse capture(UUID actorId, UUID cameraId) {
        var camera = cameras.findById(cameraId).orElseThrow(() ->
            new CameraException(ErrorCode.CAMERA_NOT_FOUND, "Camera not found"));
        var captured = client.capture(camera.getStreamKeyRef());
        var image = images.saveAndFlush(new CameraReferenceImage(cameraId, camera.getConfigVersion(),
            captured.width(), captured.height(), captured.capturedAt(), captured.jpeg()));
        audits.save(new AuditLog(actorId, "CAMERA_REFERENCE_IMAGE", "CAPTURE", image.getId(), null,
            "{\"cameraId\":\"" + cameraId + "\"}"));
        return CameraReferenceImageResponse.from(image);
    }

    public CameraReferenceImagePage list(UUID cameraId, int page, int size) {
        requireCamera(cameraId);
        if (page < 0 || size < 1 || size > 100) {
            throw new CameraException(ErrorCode.VALIDATION_FAILED, "Use page >= 0 and size 1..100");
        }
        var result = images.findSummaries(cameraId, PageRequest.of(page, size,
            Sort.by(Sort.Direction.DESC, "capturedAt", "id")));
        return new CameraReferenceImagePage(result.getContent(), page, size, result.getTotalElements());
    }

    public CameraReferenceImage image(UUID cameraId, UUID imageId) {
        requireCamera(cameraId);
        return images.findByIdAndCameraId(imageId, cameraId).orElseThrow(() ->
            new CameraException(ErrorCode.CAMERA_REFERENCE_IMAGE_NOT_FOUND, "Reference image not found"));
    }

    private void requireCamera(UUID cameraId) {
        if (!cameras.existsById(cameraId)) {
            throw new CameraException(ErrorCode.CAMERA_NOT_FOUND, "Camera not found");
        }
    }
}
