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

  @override
  Future<VehiclePage> list({int page = 0, int size = 20}) =>
      _remote.list(page: page, size: size);

  @override
  Future<Vehicle> update(Vehicle vehicle, VehicleRegistration registration) =>
      _remote.update(vehicle, registration);

  @override
  Future<void> delete(Vehicle vehicle) => _remote.delete(vehicle);
}
