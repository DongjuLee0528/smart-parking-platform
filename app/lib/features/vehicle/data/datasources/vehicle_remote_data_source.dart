import 'package:dio/dio.dart';

import '../../../../shared/api/api_client.dart';
import '../../domain/entities/vehicle.dart';
import '../models/vehicle_model.dart';

abstract interface class VehicleRemoteDataSource {
  Future<Vehicle> register(VehicleRegistration registration);
  Future<VehiclePage> list({int page = 0, int size = 20});
  Future<Vehicle> update(Vehicle vehicle, VehicleRegistration registration);
  Future<void> delete(Vehicle vehicle);
}

class DioVehicleRemoteDataSource implements VehicleRemoteDataSource {
  DioVehicleRemoteDataSource({Dio? client}) : _client = client ?? apiClient;

  final Dio _client;

  @override
  Future<Vehicle> register(VehicleRegistration registration) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/vehicles',
      data: _registrationData(registration),
    );
    final data = response.data?['data'];
    if (response.statusCode != 201 || data is! Map<String, dynamic>) {
      throw const FormatException('Invalid vehicle registration response');
    }
    final vehicle = VehicleModel.fromJson(data);
    if (vehicle.id.isEmpty || vehicle.plateNumber != registration.plateNumber) {
      throw const FormatException('Unexpected registered vehicle');
    }
    return vehicle;
  }

  @override
  Future<VehiclePage> list({int page = 0, int size = 20}) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/vehicles',
      queryParameters: {'page': page, 'size': size, 'sort': 'createdAt,asc'},
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid vehicle list response');
    }
    final result = VehicleModel.pageFromJson(data);
    if (result.page != page || result.size != size) {
      throw const FormatException('Unexpected vehicle page');
    }
    return result;
  }

  @override
  Future<Vehicle> update(Vehicle vehicle, VehicleRegistration registration) async {
    final response = await _client.patch<Map<String, dynamic>>(
      _vehiclePath(vehicle.id),
      data: {'version': vehicle.version, ..._registrationData(registration)},
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid vehicle update response');
    }
    final updated = VehicleModel.fromJson(data);
    if (updated.id != vehicle.id || updated.plateNumber != registration.plateNumber) {
      throw const FormatException('Unexpected updated vehicle');
    }
    return updated;
  }

  @override
  Future<void> delete(Vehicle vehicle) async {
    final response = await _client.delete<void>(
      _vehiclePath(vehicle.id),
      queryParameters: {'version': vehicle.version},
    );
    if (response.statusCode != 204) {
      throw const FormatException('Invalid vehicle deletion response');
    }
  }

  String _vehiclePath(String id) => '/vehicles/${Uri.encodeComponent(id)}';

  Map<String, dynamic> _registrationData(VehicleRegistration registration) => {
    'plateNumber': registration.plateNumber,
    'nickname': registration.nickname,
    'isPrimary': registration.isPrimary,
  };
}
