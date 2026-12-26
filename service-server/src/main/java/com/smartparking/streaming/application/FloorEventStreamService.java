package com.smartparking.streaming.application;

import com.smartparking.floormap.application.FloorDrawingChangedEvent;
import com.smartparking.occupancy.application.OccupancyChangedEvent;
import com.smartparking.parkingfloor.infrastructure.ParkingFloorRepository;
import com.smartparking.parkingspace.application.ParkingSpacesChangedEvent;
import com.smartparking.parkingzone.infrastructure.ParkingZoneRepository;
import com.smartparking.streaming.domain.FloorEventType;
import com.smartparking.streaming.dto.response.FloorEventResponse;
import com.smartparking.streaming.dto.response.LotSnapshotRequiredResponse;
import java.io.IOException;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.dao.DataAccessException;
import org.springframework.stereotype.Service;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@Service
public class FloorEventStreamService {
    private static final Logger log = LoggerFactory.getLogger(FloorEventStreamService.class);
    private static final int HISTORY_LIMIT = 256;
    private static final long STREAM_TIMEOUT_MILLIS = 30 * 60 * 1000L;
    private final Map<Scope, List<Subscriber>> subscribers = new ConcurrentHashMap<>();
    // Replay is process-local and bounded; multiple instances need a shared event stream.
    private final Deque<PublishedEvent> history = new ArrayDeque<>();
    private final ParkingZoneRepository zones;
    private final ParkingFloorRepository floors;

    public FloorEventStreamService(ParkingZoneRepository zones, ParkingFloorRepository floors) {
        this.zones = zones;
        this.floors = floors;
    }

    public String latestEventId(UUID floorId) {
        synchronized (history) {
            var events = history.descendingIterator();
            while (events.hasNext()) {
                var event = events.next();
                if (event.response().floorId().equals(floorId)) {
                    return event.id();
                }
            }
        }
        return null;
    }

    public SseEmitter subscribe(UUID floorId, String lastEventId) {
        return subscribe(new Scope(ScopeType.FLOOR, floorId, floorId), lastEventId);
    }

    public SseEmitter subscribeLot(UUID lotId, String lastEventId) {
        return subscribe(new Scope(ScopeType.LOT, lotId, null), lastEventId);
    }

    public SseEmitter subscribeZone(UUID zoneId, UUID floorId, String lastEventId) {
        return subscribe(new Scope(ScopeType.ZONE, zoneId, floorId), lastEventId);
    }

    private SseEmitter subscribe(Scope scope, String lastEventId) {
        var emitter = new SseEmitter(STREAM_TIMEOUT_MILLIS);
        var subscriber = new Subscriber(emitter);
        emitter.onCompletion(() -> remove(scope, emitter));
        emitter.onTimeout(() -> remove(scope, emitter));
        emitter.onError(ignored -> remove(scope, emitter));
        while (true) {
            var scopedSubscribers = subscribers.computeIfAbsent(scope, ignored -> new ArrayList<>());
            synchronized (scopedSubscribers) {
                if (subscribers.get(scope) != scopedSubscribers) continue;
                scopedSubscribers.add(subscriber);
                var missed = new ArrayList<PublishedEvent>();
                boolean found = false;
                if (lastEventId != null) {
                    synchronized (history) {
                        for (var event : history) {
                            if (event.id().equals(lastEventId) && matches(scope, event)) {
                                found = true;
                            } else if (found && matches(scope, event)) {
                                missed.add(event);
                            }
                        }
                    }
                }
                try {
                    if (!found) {
                        if (scope.type() == ScopeType.LOT) {
                            emitter.send(SseEmitter.event().name(FloorEventType.LOT_SNAPSHOT_REQUIRED.name())
                                .data(new LotSnapshotRequiredResponse(FloorEventType.LOT_SNAPSHOT_REQUIRED, scope.id())));
                        } else {
                            emitter.send(SseEmitter.event().name(FloorEventType.FLOOR_SNAPSHOT_REQUIRED.name())
                                .data(new FloorEventResponse(
                                    FloorEventType.FLOOR_SNAPSHOT_REQUIRED, scope.floorId(), null)));
                        }
                    } else {
                        for (var event : missed) {
                            if (visible(event.response())) send(subscriber, event);
                        }
                    }
                } catch (IOException | IllegalStateException exception) {
                    remove(scope, emitter);
                    emitter.completeWithError(exception);
                }
                return emitter;
            }
        }
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void publish(OccupancyChangedEvent event) {
        broadcast(new FloorEventResponse(FloorEventType.OCCUPANCY_CHANGED, event.floorId(), event.occupancy()));
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void publish(ParkingSpacesChangedEvent event) {
        broadcast(new FloorEventResponse(FloorEventType.FLOOR_SNAPSHOT_REQUIRED, event.floorId(), null));
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void publish(FloorDrawingChangedEvent event) {
        broadcast(new FloorEventResponse(FloorEventType.FLOOR_SNAPSHOT_REQUIRED, event.floorId(), null));
    }

    private void broadcast(FloorEventResponse response) {
        if (!visible(response)) return;
        UUID lotId = null;
        try {
            lotId = floors.findParkingLotIdById(response.floorId()).orElse(null);
            if (lotId == null) log.warn("Parking lot not found for floor event {}", response.floorId());
        } catch (DataAccessException exception) {
            log.warn("Parking lot lookup failed for floor event {}", response.floorId(), exception);
        }
        var published = new PublishedEvent(UUID.randomUUID().toString(), lotId, response);
        synchronized (history) {
            history.addLast(published);
            if (history.size() > HISTORY_LIMIT) history.removeFirst();
        }
        for (var entry : subscribers.entrySet()) {
            if (!matches(entry.getKey(), published)) continue;
            var scopedSubscribers = entry.getValue();
            synchronized (scopedSubscribers) {
                for (var subscriber : List.copyOf(scopedSubscribers)) {
                    try {
                        send(subscriber, published);
                    } catch (IOException | IllegalStateException exception) {
                        remove(entry.getKey(), subscriber.emitter);
                        subscriber.emitter.completeWithError(exception);
                    }
                }
            }
        }
    }

    private boolean matches(Scope scope, PublishedEvent event) {
        return switch (scope.type()) {
            case LOT -> scope.id().equals(event.lotId());
            case FLOOR -> scope.id().equals(event.response().floorId());
            case ZONE -> scope.floorId().equals(event.response().floorId()) &&
                (event.response().occupancy() == null ||
                    scope.id().equals(event.response().occupancy().zoneId()));
        };
    }

    private boolean visible(FloorEventResponse response) {
        return response.occupancy() == null || zones.existsByIdAndFloorIdAndActiveTrueAndFloorActiveTrue(
            response.occupancy().zoneId(), response.floorId());
    }

    private void send(Subscriber subscriber, PublishedEvent event) throws IOException {
        if (!subscriber.delivered.add(event.id())) return;
        if (subscriber.delivered.size() > HISTORY_LIMIT) {
            subscriber.delivered.remove(subscriber.delivered.iterator().next());
        }
        subscriber.emitter.send(SseEmitter.event().id(event.id()).name(event.response().type().name())
            .data(event.response()));
    }

    private void remove(Scope scope, SseEmitter emitter) {
        var scopedSubscribers = subscribers.get(scope);
        if (scopedSubscribers != null) {
            synchronized (scopedSubscribers) {
                scopedSubscribers.removeIf(subscriber -> subscriber.emitter == emitter);
                if (scopedSubscribers.isEmpty()) subscribers.remove(scope, scopedSubscribers);
            }
        }
    }

    private static class Subscriber {
        private final SseEmitter emitter;
        private final Set<String> delivered = new LinkedHashSet<>();

        private Subscriber(SseEmitter emitter) {
            this.emitter = emitter;
        }
    }

    private enum ScopeType { LOT, FLOOR, ZONE }
    private record Scope(ScopeType type, UUID id, UUID floorId) {}
    private record PublishedEvent(String id, UUID lotId, FloorEventResponse response) {}
}
