import '../../domain/parking_lot_detail.dart';

class ParkingLotDetailModel {
  static ParkingLotDetail fromJson(Map<String, dynamic> json) {
    final floors = (json['floors'] as List<dynamic>).map((item) {
      final floor = item as Map<String, dynamic>;
      return ParkingLotFloor(
        id: floor['id'] as String,
        name: floor['name'] as String,
        floorOrder: floor['floorOrder'] as int,
        availability: _availability(floor['availability']),
      );
    }).toList()..sort((first, second) => first.floorOrder.compareTo(second.floorOrder));

    return ParkingLotDetail(
      id: json['id'] as String,
      name: json['name'] as String,
      address: json['address'] as String,
      operatingHours: json['operatingHours'] as String,
      feeInformation: json['feeInformation'] as String,
      floors: floors,
      availability: _availability(json['availability']),
    );
  }

  static ParkingLotAvailability? _availability(Object? value) {
    if (value == null) return null;
    final json = value as Map<String, dynamic>;
    return ParkingLotAvailability(
      availableSpaces: json['availableSpaces'] as int,
      knownSpaces: json['knownSpaces'] as int,
      totalSpaces: json['totalSpaces'] as int,
      confidence: (json['confidence'] as num?)?.toDouble(),
    );
  }
}
