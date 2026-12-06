package com.smartparking.camera.api;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

import com.smartparking.aiintegration.infrastructure.AiCameraProbeClient;
import com.smartparking.audit.infrastructure.AuditLogRepository;
import com.smartparking.camera.application.CameraException;
import com.smartparking.camera.application.CameraReferenceImageService;
import com.smartparking.camera.domain.Camera;
import com.smartparking.camera.infrastructure.CameraReferenceImageRepository;
import com.smartparking.camera.infrastructure.CameraRepository;
import com.smartparking.global.error.ErrorCode;
import com.smartparking.global.security.FirebaseTokenVerifier;
import com.smartparking.global.security.Role;
import com.smartparking.parkinglot.domain.ParkingLot;
import com.smartparking.parkinglot.dto.request.CreateParkingLotRequest;
import com.smartparking.parkinglot.infrastructure.ParkingLotRepository;
import com.smartparking.service.SmartParkingServiceApplication;
import com.smartparking.user.domain.User;
import com.smartparking.user.domain.UserStatus;
import com.smartparking.user.infrastructure.UserRepository;
import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest(classes = SmartParkingServiceApplication.class)
@ActiveProfiles("test")
@Transactional
class CameraReferenceImageIntegrationTest {
    @MockitoBean FirebaseTokenVerifier verifier;
    @MockitoBean AiCameraProbeClient probeClient;
    @Autowired CameraReferenceImageService service;
    @Autowired CameraReferenceImageRepository images;
    @Autowired CameraRepository cameras;
    @Autowired ParkingLotRepository lots;
    @Autowired UserRepository users;
    @Autowired AuditLogRepository audits;
    @Autowired EntityManager entityManager;

    @Test
    void capturesImmutableImageAndListsMetadataWithoutImageBytes() {
        var actor = users.saveAndFlush(new User(null, "reference-admin", "reference-admin@example.test",
            "Admin", Role.ADMIN, UserStatus.ACTIVE));
        var lot = lots.saveAndFlush(new ParkingLot(new CreateParkingLotRequest("Lot", "Address",
            37.5, 127.0, "", "", List.of(new CreateParkingLotRequest.Floor("B1", -1, List.of("A"))))));
        var camera = cameras.saveAndFlush(new Camera(lot.getFloors().get(0).getZones().get(0),
            "Entrance", "CAMERA_ENTRANCE_RTSP"));
        var jpeg = new byte[]{(byte) 0xff, (byte) 0xd8, (byte) 0xff, (byte) 0xd9};
        var capturedAt = Instant.parse("2026-12-06T00:00:00Z");
        when(probeClient.capture("CAMERA_ENTRANCE_RTSP"))
            .thenReturn(new AiCameraProbeClient.CapturedImage(jpeg, 32, 16, capturedAt));

        var saved = service.capture(actor.getId(), camera.getId());
        entityManager.flush();
        entityManager.clear();
        assertThat(saved.width()).isEqualTo(32);
        assertThat(saved.capturedAt()).isEqualTo(capturedAt);
        assertThat(images.findById(saved.id()).orElseThrow().getContent()).isEqualTo(jpeg);
        assertThat(service.list(camera.getId(), 0, 20).items()).extracting("id").contains(saved.id());
        assertThat(audits.findAll()).anySatisfy(audit -> {
            assertThat(audit.getEntityType()).isEqualTo("CAMERA_REFERENCE_IMAGE");
            assertThat(audit.getAfterJson()).doesNotContain("CAMERA_ENTRANCE_RTSP", "255");
        });
        assertThatThrownBy(() -> service.image(camera.getId(), UUID.randomUUID()))
            .isInstanceOfSatisfying(CameraException.class,
                error -> assertThat(error.getCode()).isEqualTo(ErrorCode.CAMERA_REFERENCE_IMAGE_NOT_FOUND));
        var otherCamera = cameras.saveAndFlush(new Camera(lot.getFloors().get(0).getZones().get(0),
            "Exit", "CAMERA_EXIT_RTSP"));
        assertThatThrownBy(() -> service.image(otherCamera.getId(), saved.id()))
            .isInstanceOfSatisfying(CameraException.class,
                error -> assertThat(error.getCode()).isEqualTo(ErrorCode.CAMERA_REFERENCE_IMAGE_NOT_FOUND));
    }
}
