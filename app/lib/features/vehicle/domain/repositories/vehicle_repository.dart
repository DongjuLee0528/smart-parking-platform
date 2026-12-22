import '../entities/vehicle.dart';

abstract interface class VehicleRepository {
  Future<Vehicle> register(VehicleRegistration registration);
}
