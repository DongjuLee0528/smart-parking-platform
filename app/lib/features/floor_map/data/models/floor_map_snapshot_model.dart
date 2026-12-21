import '../../../occupancy/domain/occupancy_state.dart';
import '../../domain/floor_map_snapshot.dart';

class FloorMapSnapshotModel {
  static FloorMapSnapshot fromJson(Map<String, dynamic> json) {
    final drawing = json['drawing'] as Map<String, dynamic>?;
    return FloorMapSnapshot(
      floorId: json['floorId'] as String,
      parkingLotId: json['parkingLotId'] as String,
      floorName: json['floorName'] as String,
      mapVersion: json['mapVersion'] as int,
      eventVersion: json['eventVersion'] as String?,
      drawing: drawing == null ? null : FloorMapDrawing(
        version: drawing['version'] as int,
        mediaType: drawing['mediaType'] as String,
        width: drawing['width'] as int,
        height: drawing['height'] as int,
      ),
      zones: (json['zones'] as List<dynamic>).map((item) {
        final zone = item as Map<String, dynamic>;
        return FloorMapZone(id: zone['id'] as String, name: zone['name'] as String);
      }).toList(growable: false),
      spaces: (json['spaces'] as List<dynamic>).map((item) {
        final space = item as Map<String, dynamic>;
        return FloorMapSpace(
          id: space['id'] as String,
          zoneId: space['zoneId'] as String,
          number: space['spaceNumber'] as String,
          active: space['active'] as bool,
          state: switch (space['state']) {
            'EMPTY' => OccupancyState.empty,
            'OCCUPIED' => OccupancyState.occupied,
            _ => OccupancyState.unknown,
          },
          mapPolygon: _polygon(space['mapPolygon']),
          type: switch (space['type']) {
            'GENERAL' => ParkingSpaceType.general,
            'DISABLED' => ParkingSpaceType.disabled,
            'ELECTRIC' => ParkingSpaceType.electric,
            'COMPACT' => ParkingSpaceType.compact,
            _ => ParkingSpaceType.unknown,
          },
          observedAt: _observedAt(space['observedAt']),
        );
      }).toList(growable: false),
    );
  }

  static DateTime? _observedAt(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  static List<FloorMapPoint> _polygon(Object? value) {
    if (value is! List || value.length < 3) return const [];
    final points = <FloorMapPoint>[];
    for (final point in value) {
      if (point is! Map<String, dynamic>) return const [];
      final x = point['x'];
      final y = point['y'];
      if (x is! num || y is! num ||
          !x.isFinite || !y.isFinite || x < 0 || x > 1 || y < 0 || y > 1) {
        return const [];
      }
      points.add(FloorMapPoint(x: x.toDouble(), y: y.toDouble()));
    }
    return List.unmodifiable(points);
  }
}
