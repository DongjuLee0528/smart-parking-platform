import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/location/domain/current_location.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/data/nearby_parking_lot_api.dart';

class _Adapter implements HttpClientAdapter {
  late RequestOptions request;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    request = options;
    return ResponseBody.fromString(
      '{"data":{"items":[{"id":"lot","name":"Test lot","address":"Test address","latitude":37.5,"longitude":127,"distanceMeters":null,"realtimeAvailable":false}],"page":0,"size":20,"totalElements":21}}',
      200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late Dio dio;
  late DioNearbyParkingLotApi api;

  setUp(() {
    adapter = _Adapter();
    dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    dio.httpClientAdapter = adapter;
    api = DioNearbyParkingLotApi(client: dio);
  });
  tearDown(() => dio.close());

  test('nearby sends coordinates, radius and pagination and maps response', () async {
    final result = await api.nearby(const CurrentLocation(latitude: 37.5, longitude: 127), page: 0);
    expect(adapter.request.uri.path, '/api/v1/parking-lots/nearby');
    expect(adapter.request.queryParameters, {'lat': 37.5, 'lng': 127.0, 'radius': 5000, 'page': 0, 'size': 20});
    expect(result.items.single.id, 'lot');
    expect(result.items.single.distanceMeters, isNull);
    expect(result.hasMore, isTrue);
  });

  test('keyword lookup without location omits coordinates', () async {
    final result = await api.search('주차장', page: 0);
    expect(adapter.request.uri.path, '/api/v1/parking-lots/search');
    expect(adapter.request.queryParameters, {'keyword': '주차장', 'page': 0, 'size': 20});
    expect(result.items.single.realtimeAvailable, isFalse);
  });
}
