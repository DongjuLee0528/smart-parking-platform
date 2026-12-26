package com.smartparking.streaming.dto.response;

import com.smartparking.streaming.domain.FloorEventType;
import java.util.UUID;

public record LotSnapshotRequiredResponse(FloorEventType type, UUID lotId) {}
