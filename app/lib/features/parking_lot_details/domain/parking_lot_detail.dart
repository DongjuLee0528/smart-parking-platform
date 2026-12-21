class ParkingLotDetail {
  const ParkingLotDetail({
    required this.id,
    required this.name,
    required this.address,
    required this.operatingHours,
    required this.feeInformation,
    required this.floors,
    this.availability,
  });

  final String id;
  final String name;
  final String address;
  final String operatingHours;
  final String feeInformation;
  final List<ParkingLotFloor> floors;
  final ParkingLotAvailability? availability;
}

class ParkingLotFloor {
  const ParkingLotFloor({
    required this.id,
    required this.name,
    required this.floorOrder,
    this.availability,
  });

  final String id;
  final String name;
  final int floorOrder;
  final ParkingLotAvailability? availability;
}

class ParkingLotAvailability {
  const ParkingLotAvailability({
    required this.availableSpaces,
    required this.knownSpaces,
    required this.totalSpaces,
    this.confidence,
  });

  final int availableSpaces;
  final int knownSpaces;
  final int totalSpaces;
  final double? confidence;
}
