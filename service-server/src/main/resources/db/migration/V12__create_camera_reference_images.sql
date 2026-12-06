CREATE TABLE camera_reference_images (
    id BINARY(16) PRIMARY KEY,
    camera_id BINARY(16) NOT NULL,
    config_version BIGINT NOT NULL,
    width INTEGER NOT NULL,
    height INTEGER NOT NULL,
    captured_at DATETIME(6) NOT NULL,
    content LONGBLOB NOT NULL,
    created_at DATETIME(6) NOT NULL,
    FOREIGN KEY (camera_id) REFERENCES cameras(id)
);

CREATE INDEX idx_camera_reference_images_camera_captured
    ON camera_reference_images (camera_id, captured_at);
