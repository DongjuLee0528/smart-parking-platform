import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:smart_parking_app/features/location/application/current_location_controller.dart';
import 'package:smart_parking_app/features/location/application/location_permission_controller.dart';
import 'package:smart_parking_app/features/location/domain/current_location.dart';
import 'package:smart_parking_app/features/location/presentation/widgets/location_permission_prompt.dart';

class _FakeController extends LocationPermissionController {
  final result = Completer<LocationPermission>();
  int requests = 0;

  @override
  Future<LocationPermission> request() {
    requests++;
    return result.future;
  }
}

class _FakeCurrentLocation extends CurrentLocationController {
  @override
  Future<CurrentLocation> load() async =>
      const CurrentLocation(latitude: 37.5, longitude: 127.0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocationPermissionController', () {
    const channel = MethodChannel('flutter.baseflow.com/geolocator');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      calls.clear();
    });

    test('requests permission when ordinary denial is returned', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return LocationPermission.denied.index;
      });
      expect(await const LocationPermissionController().request(), LocationPermission.denied);
      expect(calls, ['checkPermission', 'requestPermission']);
    });

    test('does not request again when permanent denial is known', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return LocationPermission.deniedForever.index;
      });
      expect(await const LocationPermissionController().request(), LocationPermission.deniedForever);
      expect(calls, ['checkPermission']);
    });

    test('returns whether the app settings could be opened', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return false;
      });
      expect(await const LocationPermissionController().openSettings(), isFalse);
      expect(calls, ['openAppSettings']);
    });
  });
  testWidgets('explains location use before explicitly requesting permission',
      (tester) async {
    final controller = _FakeController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LocationPermissionPrompt(
          controller: controller,
          currentLocation: _FakeCurrentLocation(),
        ),
      ),
    ));
    expect(controller.requests, 0);

    await tester.tap(find.text('Nearby parking lots'));
    await tester.pumpAndSettle();
    expect(find.text('현재 위치는 가까운 주차장을 찾는 데 사용해요.'), findsOneWidget);
    expect(controller.requests, 0);

    await tester.tap(find.text('위치 권한 요청'));
    await tester.pump();
    expect(controller.requests, 1);
    expect(tester.widget<TextButton>(find.byType(TextButton)).onPressed, isNull);

    controller.result.complete(LocationPermission.whileInUse);
    await tester.pumpAndSettle();
    expect(find.text('위치 접근이 허용되었어요.'), findsOneWidget);
  });
}
