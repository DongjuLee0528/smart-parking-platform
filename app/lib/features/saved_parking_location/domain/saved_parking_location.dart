import 'entities/saved_parking_location_snapshot.dart';

class SavedParkingLocation {
  const SavedParkingLocation({
    required this.id,
    required this.vehicleId,
    required this.parkingSpaceId,
    required this.snapshot,
    required this.savedAt,
    this.releasedAt,
  });

  final String id;
  final String vehicleId;
  final String parkingSpaceId;
  final SavedParkingLocationSnapshot snapshot;
  final DateTime savedAt;
  final DateTime? releasedAt;
}
