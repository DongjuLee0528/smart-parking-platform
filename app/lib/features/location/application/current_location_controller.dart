import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../data/datasources/location_device_data_source.dart';
import '../domain/current_location.dart';

enum CurrentLocationFailure implements Exception {
  permissionDenied,
  serviceDisabled,
  timeout,
  deviceError,
}

class CurrentLocationController {
  const CurrentLocationController({
    this.device = const GeolocatorLocationDeviceDataSource(),
  });

  final LocationDeviceDataSource device;

  Future<bool> hasPermission() async {
    final permission = await device.checkPermission();
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  Future<CurrentLocation> load() async {
    try {
      if (!await hasPermission()) {
        throw CurrentLocationFailure.permissionDenied;
      }
      if (!await device.isServiceEnabled()) {
        throw CurrentLocationFailure.serviceDisabled;
      }
      return await device.getCurrentLocation();
    } on CurrentLocationFailure {
      rethrow;
    } on PermissionDeniedException {
      throw CurrentLocationFailure.permissionDenied;
    } on LocationServiceDisabledException {
      throw CurrentLocationFailure.serviceDisabled;
    } on TimeoutException {
      throw CurrentLocationFailure.timeout;
    } catch (_) {
      throw CurrentLocationFailure.deviceError;
    }
  }
}
