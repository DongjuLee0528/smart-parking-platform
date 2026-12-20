package com.smartparking.installation.dto.response;

import java.util.List;
import java.util.UUID;

public record ParkingSpaceCandidateResponse(UUID cameraId, UUID referenceImageId,
                                            int width, int height,
                                            List<GeneratedLineCandidates.LineCandidate> candidates) {}
