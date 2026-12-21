package com.smartparking.camera.api;

import com.smartparking.camera.application.CameraService;
import com.smartparking.camera.application.CameraReferenceImageService;
import com.smartparking.camera.dto.request.CreateCameraRequest;
import com.smartparking.camera.dto.request.UpdateCameraConfigurationRequest;
import com.smartparking.camera.dto.response.CameraPage;
import com.smartparking.camera.dto.response.CameraHealthResponse;
import com.smartparking.camera.dto.response.CameraResponse;
import com.smartparking.camera.dto.response.CameraReferenceImagePage;
import com.smartparking.camera.dto.response.CameraReferenceImageResponse;
import com.smartparking.global.api.ApiResponse;
import com.smartparking.global.security.CurrentUserPrincipal;
import com.smartparking.installation.application.ParkingSpaceCandidateService;
import com.smartparking.installation.dto.response.ParkingSpaceCandidateResponse;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/admin/cameras")
public class AdminCameraController {
    private final CameraService service;
    private final CameraReferenceImageService referenceImages;
    private final ParkingSpaceCandidateService candidateService;

    public AdminCameraController(CameraService service, CameraReferenceImageService referenceImages,
                                 ParkingSpaceCandidateService candidateService) {
        this.service = service;
        this.referenceImages = referenceImages;
        this.candidateService = candidateService;
    }

    @PostMapping
    public ResponseEntity<ApiResponse<CameraResponse>> create(
        @AuthenticationPrincipal CurrentUserPrincipal principal, @Valid @RequestBody CreateCameraRequest request
    ) {
        var result = service.create(principal.userId(), request);
        return ResponseEntity.created(URI.create("/api/v1/admin/cameras/" + result.id()))
            .body(new ApiResponse<>(result));
    }

    @PatchMapping("/{cameraId}")
    public ApiResponse<CameraResponse> update(
        @AuthenticationPrincipal CurrentUserPrincipal principal, @PathVariable UUID cameraId,
        @Valid @RequestBody UpdateCameraConfigurationRequest request
    ) {
        return new ApiResponse<>(service.update(principal.userId(), cameraId, request));
    }

    @GetMapping("/{cameraId}")
    public ApiResponse<CameraResponse> detail(@PathVariable UUID cameraId) {
        return new ApiResponse<>(service.detail(cameraId));
    }

    @PostMapping("/{cameraId}/connection-test")
    public ApiResponse<CameraHealthResponse> connectionTest(@PathVariable UUID cameraId) {
        return new ApiResponse<>(service.probe(cameraId));
    }

    @PostMapping("/{cameraId}/reference-images")
    public ResponseEntity<ApiResponse<CameraReferenceImageResponse>> captureReferenceImage(
        @AuthenticationPrincipal CurrentUserPrincipal principal, @PathVariable UUID cameraId
    ) {
        var image = referenceImages.capture(principal.userId(), cameraId);
        return ResponseEntity.created(URI.create("/api/v1/admin/cameras/" + cameraId +
            "/reference-images/" + image.id())).body(new ApiResponse<>(image));
    }

    @GetMapping("/{cameraId}/reference-images")
    public ApiResponse<CameraReferenceImagePage> referenceImages(@PathVariable UUID cameraId,
        @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size) {
        return new ApiResponse<>(referenceImages.list(cameraId, page, size));
    }

    @GetMapping("/{cameraId}/reference-images/{imageId}/image")
    public ResponseEntity<byte[]> referenceImage(@PathVariable UUID cameraId, @PathVariable UUID imageId) {
        var image = referenceImages.image(cameraId, imageId);
        return ResponseEntity.ok().contentType(MediaType.IMAGE_JPEG)
            .header(HttpHeaders.CACHE_CONTROL, "no-store")
            .header("X-Content-Type-Options", "nosniff")
            .header("Content-Security-Policy", "sandbox; default-src 'none'")
            .body(image.getContent());
    }

    @PostMapping("/{cameraId}/reference-images/{imageId}/candidates")
    public ApiResponse<ParkingSpaceCandidateResponse> generateCandidates(
        @PathVariable UUID cameraId, @PathVariable UUID imageId
    ) {
        return new ApiResponse<>(candidateService.generate(cameraId, imageId));
    }

    @GetMapping
    public ApiResponse<CameraPage> list(
        @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size,
        @RequestParam(defaultValue = "name,asc") String sort
    ) {
        return new ApiResponse<>(service.list(page, size, sort));
    }
}
