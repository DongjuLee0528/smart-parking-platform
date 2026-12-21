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
          state: space['state'] as String,
        );
      }).toList(growable: false),
    );
  }
}
