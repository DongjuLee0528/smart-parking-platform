import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/occupancy/domain/occupancy_state.dart';
import 'package:smart_parking_app/features/floor_map/data/floor_map_api.dart';
import 'package:smart_parking_app/features/floor_map/domain/floor_map_snapshot.dart';
import 'package:smart_parking_app/features/floor_selection/application/floor_selection_controller.dart';
import 'package:smart_parking_app/features/floor_selection/presentation/pages/floor_selection_page.dart';
import 'package:smart_parking_app/features/parking_lot_details/domain/parking_lot_detail.dart';
import 'package:smart_parking_app/shared/api/api_client.dart';
import 'package:smart_parking_app/shared/firebase/firebase_auth_boundary.dart';
import 'package:smart_parking_app/features/saved_parking_location/data/saved_parking_location_api.dart';
import 'package:smart_parking_app/features/saved_parking_location/data/models/saved_parking_location_model.dart';
import 'package:smart_parking_app/features/saved_parking_location/domain/saved_parking_location.dart';
import 'package:smart_parking_app/features/saved_parking_location/presentation/saved_parking_location_page.dart';
import 'package:smart_parking_app/features/vehicle/domain/entities/vehicle.dart';
import 'package:smart_parking_app/features/vehicle/domain/repositories/vehicle_repository.dart';

const _response = {
  'id': 'saved-1', 'vehicleId': 'vehicle-1', 'parkingSpaceId': 'space-1',
  'savedAt': '2026-12-22T03:00:00Z', 'releasedAt': null,
  'snapshot': {
    'parkingLotId': 'lot-1', 'parkingLotName': '테스트 주차장',
    'floorId': 'floor-1', 'floorName': 'B1',
    'zoneId': 'zone-1', 'zoneName': 'A구역', 'spaceNumber': 'A-01',
    'plateNumber': null, 'occupancyState': null,
  },
};

class _Adapter implements HttpClientAdapter {
  late RequestOptions request;
  int calls = 0;
  int status = 201;
  Object body = {'data': _response};

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    request = options;
    calls++;
    return ResponseBody.fromString(jsonEncode(body), status,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

class _Auth implements FirebaseAuthBoundary {
  Object session = Object();

  @override
  Object get sessionId => session;
  @override
  Stream<bool> authStateChanges() => const Stream.empty();
  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async => 'token';
  @override
  Future<void> signIn(LoginProvider provider) async {}
  @override
  Future<void> signOut() async {}
}

class _FloorApi implements FloorMapApi {
  @override
  Future<FloorMapSnapshot> loadSnapshot(String floorId) async => FloorMapSnapshot(
    floorId: floorId, parkingLotId: 'lot-1', floorName: 'B1',
    mapVersion: 1, eventVersion: null,
    zones: const [FloorMapZone(id: 'zone-1', name: 'A구역')],
    spaces: [
      FloorMapSpace(id: 'space-1', zoneId: 'zone-1', number: 'A-01',
        active: true, state: OccupancyState.empty, observedAt: DateTime.utc(2026, 12, 22)),
    ],
  );

  @override
  Future<Uint8List> loadDrawing(String floorId) => throw UnimplementedError();
}

class _Vehicles implements VehicleRepository {
  _Vehicles({this.empty = false});

  final bool empty;

  @override
  Future<VehiclePage> list({int page = 0, int size = 20}) async => VehiclePage(
    items: empty ? [] : [
      Vehicle(id: 'vehicle-1', plateNumber: '123가4567', nickname: '',
        isPrimary: true, version: 0, createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026)),
    ],
    page: page, size: size, totalElements: empty ? 0 : 1,
  );

  @override
  Future<Vehicle> register(VehicleRegistration registration) => throw UnimplementedError();
  @override
  Future<Vehicle> update(Vehicle vehicle, VehicleRegistration registration) =>
      throw UnimplementedError();
  @override
  Future<void> delete(Vehicle vehicle) => throw UnimplementedError();
}

class _PagedVehicles extends _Vehicles {
  final pages = <int>[];
  bool failInitial = true;
  bool failAppend = true;

  @override
  Future<VehiclePage> list({int page = 0, int size = 20}) async {
    pages.add(page);
    if (page == 0 && failInitial) {
      failInitial = false;
      throw StateError('initial list failed');
    }
    if (page == 1 && failAppend) {
      failAppend = false;
      throw StateError('append failed');
    }
    final first = page == 0 ? 1 : 21;
    final count = page == 0 ? size : 1;
    return VehiclePage(
      items: List.generate(count, (index) {
        final number = first + index;
        return Vehicle(id: 'vehicle-$number', plateNumber: '123가${4566 + number}',
          nickname: '', isPrimary: number == 1, version: 0,
          createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026));
      }),
      page: page, size: size, totalElements: 21,
    );
  }
}

class _SaveApi implements SavedParkingLocationApi {
  final calls = <bool>[];
  final pending = <Completer<SavedParkingLocation>>[];

  @override
  Future<SavedParkingLocation> save({
    required String vehicleId, required String parkingSpaceId, required bool confirm,
  }) {
    expect(vehicleId, 'vehicle-1');
    expect(parkingSpaceId, 'space-1');
    calls.add(confirm);
    final request = Completer<SavedParkingLocation>();
    pending.add(request);
    return request.future;
  }
}

DioException _conflict(String code) {
  final request = RequestOptions(path: '/saved-parking-locations');
  return DioException(requestOptions: request, response: Response(
    requestOptions: request, statusCode: 409, data: {'code': code},
  ), type: DioExceptionType.badResponse);
}

Future<void> _open(WidgetTester tester, _SaveApi api, {bool empty = false, VehicleRepository? vehicles}) async {
  await tester.pumpWidget(MaterialApp(home: SavedParkingLocationPage(
    parkingLotId: 'lot-1', parkingLotName: '테스트 주차장', floorId: 'floor-1', floorName: 'B1',
    zoneId: 'zone-1', zoneName: 'A구역', parkingSpaceId: 'space-1',
    spaceNumber: 'A-01', api: api, vehicleRepository: vehicles ?? _Vehicles(empty: empty),
  )));
  await tester.pumpAndSettle();
}

Future<void> _selectAndConfirm(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButton<Vehicle>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('123가4567').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('위치 저장'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.text('주차 위치 저장 확인'), findsOneWidget);
  expect(find.textContaining('123가4567 차량을 테스트 주차장 B1 A구역 A-01'), findsOneWidget);
  await tester.tap(find.text('확인'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('posts IDs and confirmation and maps a nullable server snapshot', () async {
    final adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    dio.httpClientAdapter = adapter;
    addTearDown(dio.close);
    final api = DioSavedParkingLocationApi(client: dio);
    final saved = await api.save(
      vehicleId: 'vehicle-1', parkingSpaceId: 'space-1', confirm: false,
    );
    expect(adapter.request.method, 'POST');
    expect(adapter.request.uri.path, '/api/v1/saved-parking-locations');
    expect(adapter.request.data, {
      'vehicleId': 'vehicle-1', 'parkingSpaceId': 'space-1', 'confirm': false,
    });
    expect(saved.id, 'saved-1');
    expect(saved.snapshot.parkingLotName, '테스트 주차장');
    expect(saved.snapshot.floorId, 'floor-1');
    expect(saved.snapshot.zoneId, 'zone-1');
    expect(saved.snapshot.spaceNumber, 'A-01');
    expect(saved.snapshot.plateNumber, isNull);
    expect(saved.snapshot.occupancyState, OccupancyState.unknown);
    expect(saved.savedAt, DateTime.utc(2026, 12, 22, 3));
  });

  test('rejects mismatched responses and preserves server conflict errors', () async {
    final adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    dio.httpClientAdapter = adapter;
    addTearDown(dio.close);
    final api = DioSavedParkingLocationApi(client: dio);
    await expectLater(api.save(
      vehicleId: 'other', parkingSpaceId: 'space-1', confirm: false,
    ), throwsFormatException);
    adapter.status = 409;
    adapter.body = {'code': 'EMPTY_SPACE_CONFIRM_REQUIRED'};
    await expectLater(api.save(
      vehicleId: 'vehicle-1', parkingSpaceId: 'space-1', confirm: false,
    ), throwsA(isA<DioException>().having((error) => error.response?.statusCode, 'status', 409)));
  });

  test('does not retry a previous session save under a new account', () async {
    final auth = _Auth();
    final adapter = _Adapter()..status = 409..body = {'code': 'DUPLICATE_SELECTION_CONFIRM_REQUIRED'};
    final dio = createApiClient(auth, baseUrl: 'https://service.example/api/v1');
    dio.httpClientAdapter = adapter;
    addTearDown(dio.close);
    final api = DioSavedParkingLocationApi(client: dio, auth: auth);

    await expectLater(api.save(
      vehicleId: 'vehicle-1', parkingSpaceId: 'space-1', confirm: false,
    ), throwsA(isA<DioException>()));
    expect(adapter.calls, 1);
    auth.session = Object();
    await expectLater(api.save(
      vehicleId: 'vehicle-1', parkingSpaceId: 'space-1', confirm: true,
    ), throwsStateError);
    expect(adapter.calls, 1);
  });

  testWidgets('opens only one save page with the selected parking space and warnings', (tester) async {
    final api = _SaveApi();
    await tester.pumpWidget(MaterialApp(home: FloorSelectionPage(
      parkingLotId: 'lot-1', parkingLotName: '테스트 주차장',
      floors: const [ParkingLotFloor(id: 'floor-1', name: 'B1', floorOrder: -1)],
      initialFloorId: 'floor-1',
      controller: FloorSelectionController(api: _FloorApi()),
      now: () => DateTime.utc(2026, 12, 22),
      savedLocationApi: api, vehicleRepository: _Vehicles(),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A-01'));
    await tester.pumpAndSettle();
    expect(find.textContaining('실제 주차한 주차면이 맞는지 다시 확인'), findsOneWidget);
    final open = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '내 차 위치 저장'),
    ).onPressed!;
    open();
    open();
    await tester.pumpAndSettle();
    final pageFinder = find.byType(SavedParkingLocationPage, skipOffstage: false);
    expect(pageFinder, findsOneWidget);
    final page = tester.widget<SavedParkingLocationPage>(pageFinder);
    expect(page.parkingLotId, 'lot-1');
    expect(page.parkingLotName, '테스트 주차장');
    expect(page.floorId, 'floor-1');
    expect(page.zoneId, 'zone-1');
    expect(page.parkingSpaceId, 'space-1');
    expect(page.spaceNumber, 'A-01');
    expect(api.calls, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(pageFinder, findsNothing);
    expect(find.textContaining('실제 주차한 주차면이 맞는지 다시 확인'), findsOneWidget);
  });

  testWidgets('requires selection and final confirmation and blocks repeated submits', (tester) async {
    final api = _SaveApi();
    await _open(tester, api);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '위치 저장')).onPressed, isNull);
    await _selectAndConfirm(tester);
    expect(api.calls, [false]);
    final saveButton = find.widgetWithText(FilledButton, '위치 저장');
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    api.pending.single.complete(SavedParkingLocationModel.fromJson(_response));
    await tester.pumpAndSettle();
    expect(find.text('주차 위치를 저장했어요.'), findsOneWidget);
    expect(find.text('테스트 주차장'), findsOneWidget);
    expect(find.text('위치 저장'), findsNothing);
  });

  for (final code in ['EMPTY_SPACE_CONFIRM_REQUIRED', 'DUPLICATE_SELECTION_CONFIRM_REQUIRED']) {
    testWidgets('requires explicit confirmation for $code', (tester) async {
      final api = _SaveApi();
      await _open(tester, api);
      await _selectAndConfirm(tester);
      api.pending.single.completeError(_conflict(code));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('주차 위치 재확인'), findsOneWidget);
      expect(find.textContaining('위치가'), findsWidgets);
      expect(find.textContaining('123가4567 · 테스트 주차장 B1 A구역 A-01'), findsOneWidget);
      expect(api.calls, [false]);
      await tester.tap(find.text('확인'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.calls, [false, true]);
      api.pending.last.complete(SavedParkingLocationModel.fromJson(_response));
      await tester.pumpAndSettle();
      expect(find.text('주차 위치를 저장했어요.'), findsOneWidget);
    });
  }

  testWidgets('does not make an API request if initial confirmation is cancelled', (tester) async {
    final api = _SaveApi();
    await _open(tester, api);
    await tester.tap(find.byType(DropdownButton<Vehicle>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('123가4567').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('위치 저장'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(api.calls, isEmpty);
  });

  testWidgets('does not save when the server confirmation is cancelled', (tester) async {
    final api = _SaveApi();
    await _open(tester, api);
    await _selectAndConfirm(tester);
    api.pending.single.completeError(_conflict('DUPLICATE_SELECTION_CONFIRM_REQUIRED'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(api.calls, [false]);
    expect(find.text('주차 위치를 저장했어요.'), findsNothing);
  });

  testWidgets('retries failed vehicle pages and retains the chosen vehicle', (tester) async {
    final api = _SaveApi();
    final vehicles = _PagedVehicles();
    await _open(tester, api, vehicles: vehicles);
    expect(find.text('차량 목록을 불러오지 못했어요.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '위치 저장')).onPressed, isNull);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<Vehicle>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('123가4567').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('차량 더 보기'));
    await tester.pumpAndSettle();
    expect(find.text('차량 목록을 불러오지 못했어요.'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(vehicles.pages, [0, 0, 1, 1]);
    expect(tester.widget<DropdownButton<Vehicle>>(find.byType(DropdownButton<Vehicle>)).value?.id,
      'vehicle-1');
    expect(find.text('차량 더 보기'), findsNothing);
    expect(api.calls, isEmpty);
  });

  testWidgets('does not retry again if the confirmed save also fails', (tester) async {
    final api = _SaveApi();
    await _open(tester, api);
    await _selectAndConfirm(tester);
    api.pending.single.completeError(_conflict('EMPTY_SPACE_CONFIRM_REQUIRED'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('확인'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.calls, [false, true]);
    api.pending.last.completeError(_conflict('SAVED_PARKING_LOCATION_CONFLICT'));
    await tester.pumpAndSettle();
    expect(api.calls, [false, true]);
    expect(find.text('주차 위치 재확인'), findsNothing);
    expect(find.textContaining('저장 결과를 확인하지 못했어요'), findsOneWidget);
  });

  testWidgets('does not offer a confirmation for an unrelated server conflict', (tester) async {
    final api = _SaveApi();
    await _open(tester, api);
    await _selectAndConfirm(tester);
    api.pending.single.completeError(_conflict('SAVED_PARKING_LOCATION_CONFLICT'));
    await tester.pumpAndSettle();
    expect(api.calls, [false]);
    expect(find.text('주차 위치 재확인'), findsNothing);
    expect(find.textContaining('저장 결과를 확인하지 못했어요'), findsOneWidget);
  });

  testWidgets('reports a failed request without silently submitting again', (tester) async {
    final api = _SaveApi();
    await _open(tester, api);
    await _selectAndConfirm(tester);
    api.pending.single.completeError(StateError('timeout'));
    await tester.pumpAndSettle();
    expect(api.calls, [false]);
    expect(find.textContaining('저장 결과를 확인하지 못했어요'), findsOneWidget);
    expect(find.text('주차 위치를 저장했어요.'), findsNothing);
  });

  testWidgets('does not report success for a different server location', (tester) async {
    final api = _SaveApi();
    await _open(tester, api);
    await _selectAndConfirm(tester);
    final altered = <String, dynamic>{
      ..._response,
      'snapshot': {..._response['snapshot'] as Map<String, Object?>, 'floorId': 'different'},
    };
    api.pending.single.complete(SavedParkingLocationModel.fromJson(altered));
    await tester.pumpAndSettle();
    expect(find.text('주차 위치를 저장했어요.'), findsNothing);
    expect(find.textContaining('저장 결과를 확인하지 못했어요'), findsOneWidget);
  });

  testWidgets('disables saving when no vehicle is registered', (tester) async {
    final api = _SaveApi();
    await _open(tester, api, empty: true);
    expect(find.textContaining('등록된 차량이 없어요'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '위치 저장')).onPressed, isNull);
    expect(api.calls, isEmpty);
  });
}
