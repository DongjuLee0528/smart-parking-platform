package com.smartparking.installation.application;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import com.smartparking.aiintegration.infrastructure.AiParkingSpaceCandidateClient;
import com.smartparking.camera.application.CameraException;
import com.smartparking.camera.domain.Camera;
import com.smartparking.camera.domain.CameraReferenceImage;
import com.smartparking.camera.infrastructure.CameraReferenceImageRepository;
import com.smartparking.camera.infrastructure.CameraRepository;
import com.smartparking.global.error.ErrorCode;
import com.smartparking.global.security.FirebaseTokenVerifier;
import com.smartparking.installation.dto.response.GeneratedLineCandidates;
import com.smartparking.parkinglot.domain.ParkingLot;
import com.smartparking.parkinglot.dto.request.CreateParkingLotRequest;
import com.smartparking.parkinglot.infrastructure.ParkingLotRepository;
import com.smartparking.parkingspace.dto.NormalizedPoint;
import com.smartparking.service.SmartParkingServiceApplication;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest(classes = SmartParkingServiceApplication.class)
@ActiveProfiles("test")
@Transactional
class ParkingSpaceCandidateServiceIntegrationTest {
    @MockitoBean FirebaseTokenVerifier verifier;
    @MockitoBean AiParkingSpaceCandidateClient client;
    @Autowired ParkingSpaceCandidateService service;
    @Autowired CameraRepository cameras;
    @Autowired CameraReferenceImageRepository images;
    @Autowired ParkingLotRepository lots;

    @Test
    void usesOnlySelectedCameraImageAndRejectsStaleConfiguration() {
        var lot = lots.saveAndFlush(new ParkingLot(new CreateParkingLotRequest("Lot", "Address",
            37.5, 127.0, "", "", List.of(new CreateParkingLotRequest.Floor("B1", -1, List.of("A"))))));
        var zone = lot.getFloors().get(0).getZones().get(0);
        var camera = cameras.saveAndFlush(new Camera(zone, "Entrance", "CAMERA_ENTRANCE_RTSP"));
        var otherCamera = cameras.saveAndFlush(new Camera(zone, "Exit", "CAMERA_EXIT_RTSP"));
        var jpeg = new byte[]{(byte) 0xff, (byte) 0xd8, (byte) 0xff, (byte) 0xd9};
        var image = images.saveAndFlush(new CameraReferenceImage(camera.getId(),
            camera.getConfigVersion(), 32, 16, Instant.parse("2026-12-19T00:00:00Z"), jpeg));
        when(client.generate(any(byte[].class), eq(32), eq(16))).thenReturn(
            new GeneratedLineCandidates(32, 16, List.of(new GeneratedLineCandidates.LineCandidate(
                "LINE", List.of(new NormalizedPoint(0.1, 0.2), new NormalizedPoint(0.8, 0.9))))));

        var result = service.generate(camera.getId(), image.getId());
        assertThat(result.cameraId()).isEqualTo(camera.getId());
        assertThat(result.referenceImageId()).isEqualTo(image.getId());
        assertThat(result.candidates()).hasSize(1);
        verify(client).generate(jpeg, 32, 16);

        assertThatThrownBy(() -> service.generate(otherCamera.getId(), image.getId()))
            .isInstanceOfSatisfying(CameraException.class,
                error -> assertThat(error.getCode()).isEqualTo(ErrorCode.CAMERA_REFERENCE_IMAGE_NOT_FOUND));
        verifyNoMoreInteractions(client);

        camera.configure(zone, "Entrance moved", "CAMERA_MOVED_RTSP");
        cameras.saveAndFlush(camera);
        assertThatThrownBy(() -> service.generate(camera.getId(), image.getId()))
            .isInstanceOfSatisfying(CameraException.class,
                error -> assertThat(error.getCode()).isEqualTo(ErrorCode.VERSION_CONFLICT));
        verifyNoMoreInteractions(client);
    }
}
