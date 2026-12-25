import '../entities/vehicle.dart';

abstract interface class VehicleRepository {
  Future<Vehicle> register(VehicleRegistration registration);
  Future<VehiclePage> list({int page = 0, int size = 20});
  Future<Vehicle> update(Vehicle vehicle, VehicleRegistration registration);
  Future<void> delete(Vehicle vehicle);
}
