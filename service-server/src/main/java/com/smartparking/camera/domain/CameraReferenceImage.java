package com.smartparking.camera.domain;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.AccessLevel;
import lombok.Getter;
import lombok.NoArgsConstructor;

@Entity
@Table(name = "camera_reference_images")
@Getter
@NoArgsConstructor(access = AccessLevel.PROTECTED)
public class CameraReferenceImage {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @Column(name = "camera_id", nullable = false)
    private UUID cameraId;
    @Column(name = "config_version", nullable = false)
    private long configVersion;
    @Column(nullable = false)
    private int width;
    @Column(nullable = false)
    private int height;
    @Column(name = "captured_at", nullable = false)
    private Instant capturedAt;
    @Lob @Column(nullable = false, columnDefinition = "LONGBLOB")
    private byte[] content;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public CameraReferenceImage(UUID cameraId, long configVersion, int width, int height,
                                Instant capturedAt, byte[] content) {
        this.cameraId = cameraId;
        this.configVersion = configVersion;
        this.width = width;
        this.height = height;
        this.capturedAt = capturedAt;
        this.content = content.clone();
        this.createdAt = Instant.now();
    }
}
