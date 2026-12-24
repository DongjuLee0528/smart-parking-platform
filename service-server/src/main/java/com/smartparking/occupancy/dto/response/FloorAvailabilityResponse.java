package com.smartparking.occupancy.dto.response;

import com.smartparking.parkingspace.domain.ParkingSpaceType;
import java.util.Map;
import java.util.UUID;

public record FloorAvailabilityResponse(UUID floorId, long availableSpaces,
                                        Map<ParkingSpaceType, Long> availableByType) {
}
