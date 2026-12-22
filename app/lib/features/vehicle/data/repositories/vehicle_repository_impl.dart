import '../../domain/entities/vehicle.dart';
import '../../domain/repositories/vehicle_repository.dart';
import '../datasources/vehicle_remote_data_source.dart';

class VehicleRepositoryImpl implements VehicleRepository {
  VehicleRepositoryImpl({VehicleRemoteDataSource? remote})
      : _remote = remote ?? DioVehicleRemoteDataSource();

  final VehicleRemoteDataSource _remote;

  @override
  Future<Vehicle> register(VehicleRegistration registration) =>
      _remote.register(registration);
}
