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
}
