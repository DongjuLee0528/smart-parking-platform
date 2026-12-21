import 'package:dio/dio.dart';

import '../../../shared/api/api_client.dart';
import '../../location/domain/current_location.dart';
import '../domain/parking_lot_summary.dart';

abstract interface class NearbyParkingLotApi {
  Future<ParkingLotSearchResult> nearby(CurrentLocation location, {required int page});
  Future<ParkingLotSearchResult> search(String keyword, {CurrentLocation? location, required int page});
}

class DioNearbyParkingLotApi implements NearbyParkingLotApi {
  DioNearbyParkingLotApi({Dio? client}) : _client = client ?? apiClient;

  final Dio _client;

  @override
  Future<ParkingLotSearchResult> nearby(CurrentLocation location, {required int page}) =>
      _get('/parking-lots/nearby', {
        'lat': location.latitude,
        'lng': location.longitude,
        'radius': 5000,
        'page': page,
        'size': 20,
      });

  @override
  Future<ParkingLotSearchResult> search(String keyword, {CurrentLocation? location, required int page}) =>
      _get('/parking-lots/search', {
        'keyword': keyword,
        if (location != null) 'lat': location.latitude,
        if (location != null) 'lng': location.longitude,
        'page': page,
        'size': 20,
      });

  Future<ParkingLotSearchResult> _get(String path, Map<String, dynamic> query) async {
    final response = await _client.get<Map<String, dynamic>>(path, queryParameters: query);
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid parking lot response');
    }
    return ParkingLotSearchResult.fromJson(data);
  }
}
