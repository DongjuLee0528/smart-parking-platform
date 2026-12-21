import '../../location/domain/current_location.dart';
import '../data/nearby_parking_lot_api.dart';
import '../domain/parking_lot_summary.dart';

class NearbyParkingLotSearchController {
  NearbyParkingLotSearchController({NearbyParkingLotApi? api})
      : _api = api ?? DioNearbyParkingLotApi();

  final NearbyParkingLotApi _api;

  Future<ParkingLotSearchResult> search({
    required String keyword,
    CurrentLocation? location,
    int page = 0,
  }) {
    final query = keyword.trim();
    if (query.isNotEmpty) {
      return _api.search(query, location: location, page: page);
    }
    if (location == null) {
      throw ArgumentError('A location or search keyword is required');
    }
    return _api.nearby(location, page: page);
  }
}
