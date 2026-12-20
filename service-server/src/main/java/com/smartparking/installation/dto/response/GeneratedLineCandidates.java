package com.smartparking.installation.dto.response;

import com.smartparking.parkingspace.dto.NormalizedPoint;
import java.util.List;

public record GeneratedLineCandidates(int width, int height, List<LineCandidate> candidates) {
    public record LineCandidate(String kind, List<NormalizedPoint> points) {}
}
