package com.smartparking.streaming.api;

import com.smartparking.global.error.ErrorCode;
import com.smartparking.global.security.CurrentUserPrincipal;
import com.smartparking.global.security.Role;
import com.smartparking.parkinglot.domain.OperationStatus;
import com.smartparking.parkinglot.infrastructure.ParkingLotRepository;
import com.smartparking.parkingzone.infrastructure.ParkingZoneRepository;
import com.smartparking.streaming.application.FloorEventException;
import com.smartparking.streaming.application.FloorEventStreamService;
import java.util.UUID;
import org.springframework.http.MediaType;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@RestController
public class ScopedEventController {
    private final ParkingLotRepository lots;
    private final ParkingZoneRepository zones;
    private final FloorEventStreamService stream;

    public ScopedEventController(ParkingLotRepository lots, ParkingZoneRepository zones,
                                 FloorEventStreamService stream) {
        this.lots = lots;
        this.zones = zones;
        this.stream = stream;
    }

    @GetMapping(path = "/api/v1/parking-lots/{lotId}/events", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    @Transactional(readOnly = true)
    public SseEmitter lotEvents(@PathVariable UUID lotId,
                                @RequestHeader(value = "Last-Event-ID", required = false) String lastEventId,
                                @AuthenticationPrincipal CurrentUserPrincipal principal) {
        if (lots.findById(lotId).filter(lot -> principal.role() == Role.ADMIN ||
            lot.getOperationStatus() == OperationStatus.ACTIVE).isEmpty()) {
            throw new FloorEventException(ErrorCode.PARKING_LOT_NOT_FOUND, "Parking lot not found");
        }
        return stream.subscribeLot(lotId, lastEventId);
    }

    @GetMapping(path = "/api/v1/zones/{zoneId}/events", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    @Transactional(readOnly = true)
    public SseEmitter zoneEvents(@PathVariable UUID zoneId,
                                 @RequestHeader(value = "Last-Event-ID", required = false) String lastEventId,
                                 @AuthenticationPrincipal CurrentUserPrincipal principal) {
        var zone = zones.findById(zoneId).filter(candidate -> candidate.isActive() &&
            candidate.getFloor().isActive() && (principal.role() == Role.ADMIN ||
                candidate.getFloor().getParkingLot().getOperationStatus() == OperationStatus.ACTIVE))
            .orElseThrow(() -> new FloorEventException(ErrorCode.PARKING_ZONE_NOT_FOUND, "Parking zone not found"));
        return stream.subscribeZone(zoneId, zone.getFloor().getId(), lastEventId);
    }
}
