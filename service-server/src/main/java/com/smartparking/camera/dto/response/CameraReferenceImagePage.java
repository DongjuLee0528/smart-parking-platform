package com.smartparking.camera.dto.response;

import java.util.List;

public record CameraReferenceImagePage(List<CameraReferenceImageResponse> items, int page,
                                       int size, long totalElements) {}
