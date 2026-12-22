import '../../../occupancy/domain/occupancy_state.dart';
import '../../domain/entities/saved_parking_location_snapshot.dart';
import '../../domain/saved_parking_location.dart';

class SavedParkingLocationModel {
  static SavedParkingLocation fromJson(Map<String, dynamic> json) {
    final snapshot = json['snapshot'] as Map<String, dynamic>;
    final releasedAt = json['releasedAt'] as String?;
    return SavedParkingLocation(
      id: json['id'] as String,
      vehicleId: json['vehicleId'] as String,
      parkingSpaceId: json['parkingSpaceId'] as String,
      savedAt: DateTime.parse(json['savedAt'] as String),
      releasedAt: releasedAt == null ? null : DateTime.parse(releasedAt),
      snapshot: SavedParkingLocationSnapshot(
        parkingLotId: snapshot['parkingLotId'] as String,
        parkingLotName: snapshot['parkingLotName'] as String,
        floorId: snapshot['floorId'] as String,
        floorName: snapshot['floorName'] as String,
        zoneId: snapshot['zoneId'] as String,
        zoneName: snapshot['zoneName'] as String,
        spaceNumber: snapshot['spaceNumber'] as String,
        plateNumber: snapshot['plateNumber'] as String?,
        occupancyState: switch (snapshot['occupancyState']) {
          'EMPTY' => OccupancyState.empty,
          'OCCUPIED' => OccupancyState.occupied,
          _ => OccupancyState.unknown,
        },
      ),
    );
  }
}
