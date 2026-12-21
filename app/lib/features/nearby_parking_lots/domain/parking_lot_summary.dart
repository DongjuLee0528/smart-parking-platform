class ParkingLotSummary {
  const ParkingLotSummary({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.realtimeAvailable,
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double? distanceMeters;
  final bool realtimeAvailable;

  factory ParkingLotSummary.fromJson(Map<String, dynamic> json) =>
      ParkingLotSummary(
        id: json['id'] as String,
        name: json['name'] as String,
        address: json['address'] as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        distanceMeters: (json['distanceMeters'] as num?)?.toDouble(),
        realtimeAvailable: json['realtimeAvailable'] as bool,
      );
}

class ParkingLotSearchResult {
  const ParkingLotSearchResult({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
  });

  final List<ParkingLotSummary> items;
  final int page;
  final int size;
  final int totalElements;

  bool get hasMore => (page + 1) * size < totalElements;

  factory ParkingLotSearchResult.fromJson(Map<String, dynamic> json) =>
      ParkingLotSearchResult(
        items: (json['items'] as List<dynamic>)
            .map((item) => ParkingLotSummary.fromJson(item as Map<String, dynamic>))
            .toList(growable: false),
        page: json['page'] as int,
        size: json['size'] as int,
        totalElements: json['totalElements'] as int,
      );
}
