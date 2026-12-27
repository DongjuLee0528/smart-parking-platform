import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:smart_parking_app/features/location/application/current_location_controller.dart';
import 'package:smart_parking_app/features/location/application/location_permission_controller.dart';
import 'package:smart_parking_app/features/location/domain/current_location.dart';
import 'package:smart_parking_app/features/location/presentation/widgets/location_permission_prompt.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/presentation/nearby_parking_lot_search_page.dart';

class _Permission extends LocationPermissionController {
  var result = Completer<LocationPermission>();
  int settingsRequests = 0;
  bool settingsOpened = false;

  @override
  Future<bool> openSettings() async {
    settingsRequests++;
    return settingsOpened;
  }

  @override
  Future<LocationPermission> request() => result.future;
}

class _Location extends CurrentLocationController {
  final first = Completer<CurrentLocation>();
  int requests = 0;
  Completer<CurrentLocation>? refresh;
  bool granted = true;

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<CurrentLocation> load() {
    requests++;
    if (requests == 1) return first.future;
    if (requests == 2 && refresh != null) return refresh!.future;
    return Future.value(const CurrentLocation(latitude: 37.5, longitude: 127.0));
  }
}

Future<void> _open(WidgetTester tester, _Permission permission, _Location location,
    {ValueChanged<CurrentLocation>? onLocationLoaded, VoidCallback? onLocationInvalidated}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: LocationPermissionPrompt(
      controller: permission,
      currentLocation: location,
      onLocationLoaded: onLocationLoaded,
      onLocationInvalidated: onLocationInvalidated,
    )),
  ));
  await tester.tap(find.text('위치로 주변 주차장 찾기'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('notifies the home when location becomes available or invalid', (tester) async {
    final permission = _Permission();
    final location = _Location();
    CurrentLocation? loaded;
    var invalidations = 0;
    await _open(tester, permission, location,
      onLocationLoaded: (value) => loaded = value,
      onLocationInvalidated: () => invalidations++);

    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    location.first.complete(const CurrentLocation(latitude: 37.1, longitude: 127.1));
    await tester.pumpAndSettle();
    expect(loaded?.latitude, 37.1);
    final beforeRevocation = invalidations;

    location.granted = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(invalidations, greaterThan(beforeRevocation));
  });

  testWidgets('waits for permission and retries a failed lookup once tapped', (tester) async {
    final permission = _Permission();
    final location = _Location();
    await _open(tester, permission, location);
    expect(location.requests, 0);

    final permissionButton = find.widgetWithText(TextButton, '위치 권한 요청');
    await tester.tap(permissionButton);
    await tester.pump();
    expect(location.requests, 0);

    permission.result.complete(LocationPermission.whileInUse);
    await tester.pump();
    expect(location.requests, 1);
    expect(tester.widget<TextButton>(permissionButton).onPressed, isNull);

    location.first.completeError(CurrentLocationFailure.serviceDisabled);
    await tester.pumpAndSettle();
    expect(find.text('기기의 위치 서비스를 켜 주세요.'), findsOneWidget);
    await tester.tap(find.text('위치 조회 다시 시도'));
    await tester.pumpAndSettle();
    expect(location.requests, 2);
    expect(find.text('현재 위치를 확인했어요.'), findsOneWidget);
  });

  testWidgets('refresh is explicit and blocks duplicate requests while pending', (tester) async {
    final permission = _Permission();
    final location = _Location()..refresh = Completer<CurrentLocation>();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    location.first.complete(const CurrentLocation(latitude: 37.5, longitude: 127.0));
    await tester.pumpAndSettle();

    final refreshButton = find.widgetWithText(TextButton, '현재 위치 다시 조회');
    expect(location.requests, 1);
    await tester.tap(refreshButton);
    await tester.pump();
    expect(location.requests, 2);
    expect(tester.widget<TextButton>(refreshButton).onPressed, isNull);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, '위치 권한 요청')).onPressed, isNull);
    expect(find.text('현재 위치를 확인했어요.'), findsNothing);
    await tester.tap(refreshButton, warnIfMissed: false);
    await tester.pump();
    expect(location.requests, 2);

    location.refresh!.complete(const CurrentLocation(latitude: 37.6, longitude: 127.1));
    await tester.pumpAndSettle();
    expect(find.text('현재 위치를 확인했어요.'), findsOneWidget);
    expect(tester.widget<TextButton>(refreshButton).onPressed, isNotNull);
  });

  testWidgets('refresh timeout clears success state and permits retry', (tester) async {
    final permission = _Permission();
    final location = _Location()..refresh = Completer<CurrentLocation>();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    location.first.complete(const CurrentLocation(latitude: 37.5, longitude: 127.0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('현재 위치 다시 조회'));
    await tester.pump();
    location.refresh!.completeError(CurrentLocationFailure.timeout);
    await tester.pumpAndSettle();

    expect(find.text('현재 위치를 확인했어요.'), findsNothing);
    expect(find.text('현재 위치를 확인하는 데 시간이 너무 오래 걸렸어요.'), findsOneWidget);
    await tester.tap(find.text('위치 조회 다시 시도'));
    await tester.pumpAndSettle();
    expect(location.requests, 3);
    expect(find.text('현재 위치를 확인했어요.'), findsOneWidget);
  });

  testWidgets('refresh handles revoked permission and retains manual search', (tester) async {
    final permission = _Permission();
    final location = _Location()..refresh = Completer<CurrentLocation>();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    location.first.complete(const CurrentLocation(latitude: 37.5, longitude: 127.0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('현재 위치 다시 조회'));
    await tester.pump();
    location.refresh!.completeError(CurrentLocationFailure.permissionDenied);
    await tester.pumpAndSettle();

    expect(find.text('현재 위치를 확인했어요.'), findsNothing);
    expect(find.text('현재 위치를 확인하려면 위치 권한을 허용해 주세요.'), findsOneWidget);
    expect(find.text('주차장명·주소로 찾기'), findsOneWidget);
  });

  testWidgets('revocation detected in search clears the parent coordinates after returning', (tester) async {
    final permission = _Permission();
    final location = _Location();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    location.first.complete(const CurrentLocation(latitude: 37.1, longitude: 127.1));
    await tester.pumpAndSettle();
    expect(find.text('현재 위치를 확인했어요.'), findsOneWidget);

    location.granted = false;
    await tester.tap(find.text('주변 주차장 찾기'));
    await tester.pumpAndSettle();
    expect(find.text('위치 권한을 확인하거나 주차장명·주소로 검색해 주세요.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('현재 위치를 확인했어요.'), findsNothing);
    expect(find.text('주변 주차장 찾기'), findsNothing);
    expect(find.text('주차장명·주소로 찾기'), findsOneWidget);

    location.granted = true;
    await tester.tap(find.text('주차장명·주소로 찾기'));
    await tester.pumpAndSettle();
    expect(tester.widget<NearbyParkingLotSearchPage>(find.byType(NearbyParkingLotSearchPage)).location, isNull);
    expect(location.requests, 1);
  });

  testWidgets('resume after permission revocation clears cached location until explicitly queried again', (tester) async {
    final permission = _Permission();
    final location = _Location();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    location.first.complete(const CurrentLocation(latitude: 37.1, longitude: 127.1));
    await tester.pumpAndSettle();

    location.granted = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('현재 위치를 확인했어요.'), findsNothing);
    expect(find.text('주변 주차장 찾기'), findsNothing);

    location.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('주변 주차장 찾기'), findsNothing);
    expect(location.requests, 1);

    permission.result = Completer<LocationPermission>();
    location.refresh = Completer<CurrentLocation>();
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    await tester.pump();
    expect(location.requests, 2);
    expect(find.text('주변 주차장 찾기'), findsNothing);
    location.refresh!.complete(const CurrentLocation(latitude: 37.6, longitude: 127.6));
    await tester.pumpAndSettle();
    expect(find.text('주변 주차장 찾기'), findsOneWidget);
  });

  testWidgets('permission restored before resume still discards the previous location', (tester) async {
    final permission = _Permission();
    final location = _Location();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.whileInUse);
    location.first.complete(const CurrentLocation(latitude: 37.1, longitude: 127.1));
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    location.granted = false;
    location.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('주변 주차장 찾기'), findsNothing);
    expect(find.text('현재 위치를 다시 확인해 주세요.'), findsOneWidget);
    await tester.tap(find.text('주차장명·주소로 찾기'));
    await tester.pumpAndSettle();
    expect(tester.widget<NearbyParkingLotSearchPage>(find.byType(NearbyParkingLotSearchPage)).location, isNull);
    expect(location.requests, 1);
  });

  testWidgets('ordinary denial allows retry and opens manual search without coordinates', (tester) async {
    final permission = _Permission();
    final location = _Location();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.denied);
    await tester.pumpAndSettle();
    expect(location.requests, 0);
    expect(find.text('위치 접근이 허용되지 않았어요.'), findsOneWidget);
    expect(find.text('위치 권한 다시 요청'), findsOneWidget);
    expect(find.text('앱 설정 열기'), findsNothing);
    await tester.tap(find.text('주차장명·주소로 찾기'));
    await tester.pumpAndSettle();
    expect(find.text('주차장 찾기'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(location.requests, 0);
  });

  testWidgets('permanent denial offers settings and manual search without coordinates', (tester) async {
    final permission = _Permission();
    final location = _Location();
    await _open(tester, permission, location);
    await tester.tap(find.text('위치 권한 요청'));
    permission.result.complete(LocationPermission.deniedForever);
    await tester.pumpAndSettle();
    expect(location.requests, 0);
    expect(find.text('위치 권한 다시 확인'), findsOneWidget);
    expect(find.text('앱 설정 열기'), findsOneWidget);
    expect(find.text('주차장명·주소로 찾기'), findsOneWidget);
    await tester.tap(find.text('앱 설정 열기'));
    await tester.pumpAndSettle();
    expect(permission.settingsRequests, 1);
    expect(find.text('앱 설정을 열지 못했어요. 기기 설정에서 위치 권한을 확인해 주세요.'), findsOneWidget);
    permission.settingsOpened = true;
    await tester.tap(find.text('앱 설정 열기'));
    await tester.pumpAndSettle();
    expect(permission.settingsRequests, 2);
    expect(location.requests, 0);
    await tester.tap(find.text('주차장명·주소로 찾기'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });
}
