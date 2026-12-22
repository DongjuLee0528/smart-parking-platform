import 'package:dio/dio.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/firebase/firebase_auth_boundary.dart';
import '../domain/saved_parking_location.dart';
import 'models/saved_parking_location_model.dart';

abstract interface class SavedParkingLocationApi {
  Future<SavedParkingLocation> save({
    required String vehicleId,
    required String parkingSpaceId,
    required bool confirm,
  });
}

class DioSavedParkingLocationApi implements SavedParkingLocationApi {
  DioSavedParkingLocationApi({Dio? client, FirebaseAuthBoundary? auth})
      : _client = client ?? apiClient,
        _auth = auth ?? (client == null ? FirebaseAuthentication() : null) {
    _session = _auth?.sessionId;
  }

  final Dio _client;
  final FirebaseAuthBoundary? _auth;
  late final Object? _session;

  void _ensureSession() {
    if (_auth != null && (_session == null || !identical(_session, _auth.sessionId))) {
      throw StateError('The parking save authentication session changed.');
    }
  }

  @override
  Future<SavedParkingLocation> save({
    required String vehicleId,
    required String parkingSpaceId,
    required bool confirm,
  }) async {
    _ensureSession();
    final Response<Map<String, dynamic>> response;
    try {
      response = await _client.post<Map<String, dynamic>>(
        '/saved-parking-locations',
        data: {
          'vehicleId': vehicleId,
          'parkingSpaceId': parkingSpaceId,
          'confirm': confirm,
        },
        options: _auth == null ? null : Options(extra: {'authSession': _session}),
      );
    } on DioException {
      _ensureSession();
      rethrow;
    }
    _ensureSession();
    final data = response.data?['data'];
    if (response.statusCode != 201 || data is! Map<String, dynamic>) {
      throw const FormatException('Invalid saved parking location response');
    }
    final location = SavedParkingLocationModel.fromJson(data);
    if (location.id.isEmpty || location.vehicleId != vehicleId ||
        location.parkingSpaceId != parkingSpaceId || location.releasedAt != null) {
      throw const FormatException('Unexpected saved parking location');
    }
    return location;
  }
}
