import '../../../occupancy/domain/occupancy_state.dart';

class SavedParkingLocationSnapshot {
  const SavedParkingLocationSnapshot({
    required this.parkingLotId,
    required this.parkingLotName,
    required this.floorId,
    required this.floorName,
    required this.zoneId,
    required this.zoneName,
    required this.spaceNumber,
    required this.plateNumber,
    required this.occupancyState,
  });

  final String parkingLotId;
  final String parkingLotName;
  final String floorId;
  final String floorName;
  final String zoneId;
  final String zoneName;
  final String spaceNumber;
  final String? plateNumber;
  final OccupancyState occupancyState;
}
