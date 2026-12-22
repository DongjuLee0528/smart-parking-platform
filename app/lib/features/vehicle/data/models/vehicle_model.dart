import '../../domain/entities/vehicle.dart';

class VehicleModel {
  static Vehicle fromJson(Map<String, dynamic> json) => Vehicle(
    id: json['id'] as String,
    plateNumber: json['plateNumber'] as String,
    nickname: json['nickname'] as String,
    isPrimary: json['isPrimary'] as bool,
    version: json['version'] as int,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  static VehiclePage pageFromJson(Map<String, dynamic> json) {
    final page = json['page'] as int;
    final size = json['size'] as int;
    final totalElements = json['totalElements'] as int;
    if (page < 0 || size < 1 || totalElements < 0) {
      throw const FormatException('Invalid vehicle page');
    }
    return VehiclePage(
      items: (json['items'] as List<dynamic>)
          .map((item) => fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      page: page,
      size: size,
      totalElements: totalElements,
    );
  }
}
