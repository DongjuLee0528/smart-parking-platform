import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/parking_lot_details/data/models/parking_lot_detail_model.dart';
import 'package:smart_parking_app/features/parking_lot_details/data/parking_lot_detail_api.dart';
import 'package:smart_parking_app/features/parking_lot_details/domain/repositories/parking_lot_detail_repository.dart';

class _DetailAdapter implements HttpClientAdapter {
  late RequestOptions request;
  int status = 200;
  String body = '{"data":{"id":"lot","name":"Test lot","address":"Test address","operatingHours":"Always","feeInformation":"Free","floors":[]}}';

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    request = options;
    return ResponseBody.fromString(body, status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('detail API requests the selected lot path and maps the server data envelope', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    addTearDown(dio.close);
    final adapter = _DetailAdapter();
    dio.httpClientAdapter = adapter;
    final detail = await DioParkingLotDetailApi(client: dio).load('lot');
    expect(adapter.request.uri.path, '/api/v1/parking-lots/lot');
    expect(adapter.request.method, 'GET');
    expect(detail.id, 'lot');
    expect(detail.operatingHours, 'Always');
    expect(detail.availability, isNull);
  });

  test('detail API surfaces a 404 and rejects a mismatched response identifier', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    addTearDown(dio.close);
    final adapter = _DetailAdapter()..status = 404;
    dio.httpClientAdapter = adapter;
    final api = DioParkingLotDetailApi(client: dio);
    await expectLater(api.load('lot'), throwsA(isA<DioException>().having(
      (error) => error.response?.statusCode, 'status', 404,
    )));
    adapter.status = 200;
    await expectLater(api.load('different-lot'), throwsFormatException);
  });
  test('detail repository contract is declared', () {
    expect(ParkingLotDetailRepository, isNotNull);
  });

  test('maps server detail fields and orders floors without inventing availability', () {
    final detail = ParkingLotDetailModel.fromJson({
      'id': 'lot', 'name': 'Test lot', 'address': 'Test address',
      'operatingHours': 'Always', 'feeInformation': 'Free',
      'availability': {
        'availableSpaces': 2, 'knownSpaces': 5, 'totalSpaces': 10, 'confidence': 0.8,
      },
      'floors': [
        {'id': 'upper', 'name': '1F', 'floorOrder': 1, 'zones': []},
        {'id': 'lower', 'name': 'B1', 'floorOrder': -1, 'zones': []},
      ],
    });
    expect(detail.id, 'lot');
    expect(detail.feeInformation, 'Free');
    expect(detail.availability?.availableSpaces, 2);
    expect(detail.availability?.confidence, 0.8);
    expect(detail.floors.map((floor) => floor.id), ['lower', 'upper']);
    expect(detail.floors.first.availability, isNull);
  });

  test('absent availability remains null', () {
    final detail = ParkingLotDetailModel.fromJson({
      'id': 'lot', 'name': 'Test lot', 'address': 'Test address',
      'operatingHours': '', 'feeInformation': '', 'floors': [],
    });
    expect(detail.availability, isNull);
    expect(detail.floors, isEmpty);
  });
}
