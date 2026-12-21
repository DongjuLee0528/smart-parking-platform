import '../../occupancy/domain/occupancy_state.dart';

const floorObservationMaxAge = Duration(minutes: 5);

class FloorMapSnapshot {
  const FloorMapSnapshot({
    required this.floorId,
    required this.parkingLotId,
    required this.floorName,
    required this.mapVersion,
    required this.eventVersion,
    required this.zones,
    required this.spaces,
    this.drawing,
  });

  final String floorId;
  final String parkingLotId;
  final String floorName;
  final int mapVersion;
  final String? eventVersion;
  final FloorMapDrawing? drawing;
  final List<FloorMapZone> zones;
  final List<FloorMapSpace> spaces;
}

class FloorMapDrawing {
  const FloorMapDrawing({
    required this.version,
    required this.mediaType,
    required this.width,
    required this.height,
  });

  final int version;
  final String mediaType;
  final int width;
  final int height;
}

class FloorMapZone {
  const FloorMapZone({required this.id, required this.name});

  final String id;
  final String name;
}

enum ParkingSpaceType {
  general,
  disabled,
  electric,
  compact,
  unknown,
}

class FloorMapSpace {
  const FloorMapSpace({
    required this.id,
    required this.zoneId,
    required this.number,
    required this.active,
    required this.state,
    this.mapPolygon = const [],
    this.type = ParkingSpaceType.unknown,
    this.observedAt,
  });

  final String id;
  final String zoneId;
  final String number;
  final bool active;
  final OccupancyState state;
  final List<FloorMapPoint> mapPolygon;
  final ParkingSpaceType type;
  final DateTime? observedAt;

  bool isObservationStaleAt(DateTime now) => observedAt != null &&
      !observedAt!.add(floorObservationMaxAge).isAfter(now);
}

class FloorMapPoint {
  const FloorMapPoint({required this.x, required this.y});

  final double x;
  final double y;
}
