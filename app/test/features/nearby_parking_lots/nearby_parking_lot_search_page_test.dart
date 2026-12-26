import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/location/application/current_location_controller.dart';
import 'package:smart_parking_app/features/location/domain/current_location.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/application/nearby_parking_lot_search_controller.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/data/nearby_parking_lot_api.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/domain/parking_lot_summary.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/presentation/nearby_parking_lot_search_page.dart';

class _PermissionController extends CurrentLocationController {
  bool granted = true;

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<CurrentLocation> load() async =>
      const CurrentLocation(latitude: 37.6, longitude: 127.1);
}

class _Api implements NearbyParkingLotApi {
  var result = Completer<ParkingLotSearchResult>();
  String? keyword;
  CurrentLocation? location;
  int calls = 0;

  @override
  Future<ParkingLotSearchResult> nearby(CurrentLocation location, {required int page}) {
    this.location = location;
    calls++;
    return result.future;
  }

  @override
  Future<ParkingLotSearchResult> search(String keyword, {CurrentLocation? location, required int page}) {
    this.keyword = keyword;
    this.location = location;
    calls++;
    return result.future;
  }
}

const _lot = ParkingLotSummary(
  id: 'lot', name: '코엑스 주차장', address: '서울 강남구', latitude: 37.5,
  longitude: 127.0, distanceMeters: 120, realtimeAvailable: true,
);

void main() {
  testWidgets('submits a name or address without coordinates and handles no results', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      controller: NearbyParkingLotSearchController(api: api),
    )));
    expect(find.text('주차장 찾기'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '서울 강남구');
    await tester.tap(find.text('검색'));
    await tester.pump();
    expect(api.keyword, '서울 강남구');
    expect(api.location, isNull);
    expect(api.calls, 1);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    api.result.complete(const ParkingLotSearchResult(items: [], page: 0, size: 20, totalElements: 0));
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없어요.'), findsOneWidget);
  });

  testWidgets('nearby search uses the provided location and displays actual returned rows', (tester) async {
    final api = _Api();
    const location = CurrentLocation(latitude: 37.5, longitude: 127);
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      location: location,
      currentLocation: _PermissionController(),
      controller: NearbyParkingLotSearchController(api: api),
    )));
    await tester.pump();
    expect(api.location, same(location));
    expect(api.calls, 1);
    api.result.complete(const ParkingLotSearchResult(items: [_lot], page: 0, size: 20, totalElements: 1));
    await tester.pumpAndSettle();
    expect(find.text('코엑스 주차장'), findsOneWidget);
    expect(find.text('120 m'), findsOneWidget);
  });

  testWidgets('revoked permission discards coordinates and prior results before keyword search', (tester) async {
    final api = _Api();
    final permission = _PermissionController();
    const location = CurrentLocation(latitude: 37.5, longitude: 127);
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      location: location,
      currentLocation: permission,
      controller: NearbyParkingLotSearchController(api: api),
    )));
    await tester.pump();
    expect(api.location, same(location));
    api.result.complete(const ParkingLotSearchResult(items: [_lot], page: 0, size: 20, totalElements: 1));
    await tester.pumpAndSettle();
    expect(find.text('코엑스 주차장'), findsOneWidget);

    permission.granted = false;
    api.result = Completer<ParkingLotSearchResult>();
    await tester.enterText(find.byType(TextField), '서울');
    await tester.tap(find.text('검색'));
    await tester.pump();
    expect(api.calls, 2);
    expect(api.keyword, '서울');
    expect(api.location, isNull);
    expect(find.text('코엑스 주차장'), findsNothing);
    api.result.complete(const ParkingLotSearchResult(items: [], page: 0, size: 20, totalElements: 0));
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없어요.'), findsOneWidget);
  });

  testWidgets('revocation on resume discards an in-flight location result even after permission is restored', (tester) async {
    final api = _Api();
    final permission = _PermissionController();
    var invalidations = 0;
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      location: const CurrentLocation(latitude: 37.5, longitude: 127),
      currentLocation: permission,
      controller: NearbyParkingLotSearchController(api: api),
      onLocationInvalidated: (_) => invalidations++,
    )));
    await tester.pump();
    expect(api.calls, 1);
    permission.granted = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(invalidations, 1);
    permission.granted = true;
    api.result.complete(const ParkingLotSearchResult(items: [_lot], page: 0, size: 20, totalElements: 1));
    await tester.pumpAndSettle();
    expect(find.text('코엑스 주차장'), findsNothing);
    api.result = Completer<ParkingLotSearchResult>();
    await tester.enterText(find.byType(TextField), '서울');
    await tester.tap(find.text('검색'));
    await tester.pump();
    expect(api.location, isNull);
    expect(api.calls, 2);
    api.result.complete(const ParkingLotSearchResult(items: [], page: 0, size: 20, totalElements: 0));
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없어요.'), findsOneWidget);
  });

  testWidgets('resume invalidates cached coordinates even if permission is granted again', (tester) async {
    final api = _Api();
    final permission = _PermissionController();
    final invalidations = <bool>[];
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      location: const CurrentLocation(latitude: 37.5, longitude: 127),
      currentLocation: permission,
      controller: NearbyParkingLotSearchController(api: api),
      onLocationInvalidated: invalidations.add,
    )));
    await tester.pump();
    api.result.complete(const ParkingLotSearchResult(items: [_lot], page: 0, size: 20, totalElements: 1));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    permission.granted = false;
    permission.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(invalidations, [false]);
    expect(find.text('코엑스 주차장'), findsNothing);

    api.result = Completer<ParkingLotSearchResult>();
    await tester.enterText(find.byType(TextField), '서울');
    await tester.tap(find.text('검색'));
    await tester.pump();
    expect(api.location, isNull);
    api.result.complete(const ParkingLotSearchResult(items: [], page: 0, size: 20, totalElements: 0));
    await tester.pumpAndSettle();
  });

  testWidgets('refresh after a failed keyword search uses the latest submitted keyword', (tester) async {
    final api = _Api();
    final permission = _PermissionController();
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      location: const CurrentLocation(latitude: 37.5, longitude: 127),
      currentLocation: permission,
      controller: NearbyParkingLotSearchController(api: api),
    )));
    await tester.pump();
    api.result.complete(const ParkingLotSearchResult(items: [_lot], page: 0, size: 20, totalElements: 1));
    await tester.pumpAndSettle();
    api.result = Completer<ParkingLotSearchResult>();
    await tester.enterText(find.byType(TextField), '첫 번째');
    await tester.tap(find.text('검색'));
    await tester.pump();
    api.result.complete(const ParkingLotSearchResult(items: [_lot], page: 0, size: 20, totalElements: 1));
    await tester.pumpAndSettle();

    api.result = Completer<ParkingLotSearchResult>();
    await tester.enterText(find.byType(TextField), '새 검색어');
    await tester.tap(find.text('검색'));
    await tester.pump();
    api.result.completeError(StateError('network'));
    await tester.pumpAndSettle();

    api.result = Completer<ParkingLotSearchResult>();
    await tester.tap(find.text('현재 위치 및 검색 결과 새로고침'));
    await tester.pump();
    expect(api.keyword, '새 검색어');
    expect(api.location?.latitude, 37.6);
    api.result.complete(const ParkingLotSearchResult(items: [], page: 0, size: 20, totalElements: 0));
    await tester.pumpAndSettle();
  });

  testWidgets('search failure renders an error and enables retry', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      controller: NearbyParkingLotSearchController(api: api),
    )));
    await tester.enterText(find.byType(TextField), 'parking');
    await tester.tap(find.text('검색'));
    await tester.pump();
    api.result.completeError(StateError('network failure'));
    await tester.pumpAndSettle();
    expect(find.text('주차장 검색에 실패했어요. 연결을 확인하고 다시 시도해 주세요.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgets('403 shows a permission error without replacing it with a network error', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(home: NearbyParkingLotSearchPage(
      controller: NearbyParkingLotSearchController(api: api),
    )));
    await tester.enterText(find.byType(TextField), 'parking');
    await tester.tap(find.text('검색'));
    await tester.pump();
    final request = RequestOptions(path: '/parking-lots/search');
    api.result.completeError(DioException(
      requestOptions: request,
      response: Response<dynamic>(requestOptions: request, statusCode: 403),
    ));
    await tester.pumpAndSettle();
    expect(find.text('접근 권한이 없어요.'), findsOneWidget);
    expect(find.textContaining('연결을 확인하고'), findsNothing);
  });
}
