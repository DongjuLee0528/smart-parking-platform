package com.smartparking.camera.infrastructure;

import com.smartparking.camera.domain.CameraReferenceImage;
import com.smartparking.camera.dto.response.CameraReferenceImageResponse;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface CameraReferenceImageRepository extends JpaRepository<CameraReferenceImage, UUID> {
    @Query("select new com.smartparking.camera.dto.response.CameraReferenceImageResponse(" +
        "i.id, i.cameraId, i.configVersion, i.width, i.height, i.capturedAt) " +
        "from CameraReferenceImage i where i.cameraId = :cameraId")
    Page<CameraReferenceImageResponse> findSummaries(@Param("cameraId") UUID cameraId, Pageable pageable);
    Optional<CameraReferenceImage> findByIdAndCameraId(UUID id, UUID cameraId);
}
