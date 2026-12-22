import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/vehicle/data/datasources/vehicle_remote_data_source.dart';
import 'package:smart_parking_app/features/vehicle/data/repositories/vehicle_repository_impl.dart';
import 'package:smart_parking_app/features/vehicle/domain/entities/vehicle.dart';

class _Adapter implements HttpClientAdapter {
  late RequestOptions request;
  int status = 201;
  String body = '{"data":{"id":"vehicle-1","plateNumber":"123가4567","nickname":"내 차","isPrimary":true,"version":0,"createdAt":"2026-12-22T03:00:00Z","updatedAt":"2026-12-22T03:00:00Z"}}';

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
  test('validates and normalizes plates using the server format', () {
    expect(VehicleRegistration.isValidPlate('12가3456'), isTrue);
    expect(VehicleRegistration.isValidPlate('서울 123가-4567'), isTrue);
    expect(VehicleRegistration.isValidPlate('1234가4567'), isFalse);
    expect(VehicleRegistration.isValidPlate('12AB3456'), isFalse);
    expect(VehicleRegistration.isValidPlate(''), isFalse);
    expect(VehicleRegistration(plateNumber: ' 123가-4567 ', nickname: ' 내 차 ').plateNumber,
      '123가4567');
    expect(VehicleRegistration(plateNumber: '12가3456').isPrimary, isFalse);
    expect(() => VehicleRegistration(plateNumber: 'invalid'), throwsFormatException);
    expect(() => VehicleRegistration(plateNumber: '12가3456', nickname: 'a' * 101),
      throwsFormatException);
  });

  test('registers through POST /vehicles and maps the server response', () async {
    final adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    addTearDown(dio.close);
    dio.httpClientAdapter = adapter;
    final repository = VehicleRepositoryImpl(remote: DioVehicleRemoteDataSource(client: dio));
    final result = await repository.register(VehicleRegistration(
      plateNumber: '123가-4567', nickname: ' 내 차 ', isPrimary: true,
    ));
    expect(adapter.request.method, 'POST');
    expect(adapter.request.uri.path, '/api/v1/vehicles');
    expect(adapter.request.data, {
      'plateNumber': '123가4567', 'nickname': '내 차', 'isPrimary': true,
    });
    expect(result.id, 'vehicle-1');
    expect(result.plateNumber, '123가4567');
    expect(result.nickname, '내 차');
    expect(result.isPrimary, isTrue);
    expect(result.version, 0);
    expect(result.createdAt, DateTime.utc(2026, 12, 22, 3));
  });

  test('does not report success for a duplicate or malformed server result', () async {
    final adapter = _Adapter()..status = 409..body = '{"code":"VEHICLE_CONFLICT"}';
    final dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    addTearDown(dio.close);
    dio.httpClientAdapter = adapter;
    final repository = VehicleRepositoryImpl(remote: DioVehicleRemoteDataSource(client: dio));
    final request = VehicleRegistration(plateNumber: '123가4567');
    await expectLater(repository.register(request), throwsA(isA<DioException>().having(
      (error) => error.response?.statusCode, 'status', 409,
    )));
    adapter.status = 201;
    adapter.body = '{"data":null}';
    await expectLater(repository.register(request), throwsFormatException);
  });
}
