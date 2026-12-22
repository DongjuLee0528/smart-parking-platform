import 'package:dio/dio.dart';

import '../../../../shared/api/api_client.dart';
import '../../domain/entities/vehicle.dart';
import '../models/vehicle_model.dart';

abstract interface class VehicleRemoteDataSource {
  Future<Vehicle> register(VehicleRegistration registration);
}

class DioVehicleRemoteDataSource implements VehicleRemoteDataSource {
  DioVehicleRemoteDataSource({Dio? client}) : _client = client ?? apiClient;

  final Dio _client;

  @override
  Future<Vehicle> register(VehicleRegistration registration) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/vehicles',
      data: {
        'plateNumber': registration.plateNumber,
        'nickname': registration.nickname,
        'isPrimary': registration.isPrimary,
      },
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
}
