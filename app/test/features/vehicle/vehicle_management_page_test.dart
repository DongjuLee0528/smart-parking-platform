import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/vehicle/domain/entities/vehicle.dart';
import 'package:smart_parking_app/features/vehicle/domain/repositories/vehicle_repository.dart';
import 'package:smart_parking_app/features/vehicle/presentation/pages/vehicle_management_page.dart';
import 'package:smart_parking_app/main.dart';

import '../../helpers/fake_auth.dart';

class _Repository implements VehicleRepository {
  final requests = <VehicleRegistration>[];
  var result = Completer<Vehicle>();

  @override
  Future<Vehicle> register(VehicleRegistration registration) {
    requests.add(registration);
    return result.future;
  }
}

final _vehicle = Vehicle(
  id: 'vehicle-1', plateNumber: '123가4567', nickname: '내 차',
  isPrimary: true, version: 0,
  createdAt: DateTime.utc(2026, 12, 22, 3),
  updatedAt: DateTime.utc(2026, 12, 22, 3),
);

Future<void> _open(WidgetTester tester, _Repository repository) =>
    tester.pumpWidget(MaterialApp(home: VehicleManagementPage(repository: repository)));

void main() {
  testWidgets('authenticated home opens the vehicle registration form', (tester) async {
    final auth = FakeAuth(signedIn: true);
    addTearDown(auth.changes.close);
    await tester.pumpWidget(SmartParkingApp(auth: auth, verifyUser: () async {}));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('차량 등록'));
    await tester.tap(find.text('차량 등록'));
    await tester.pumpAndSettle();
    expect(find.byType(VehicleManagementPage), findsOneWidget);
    expect(find.byKey(const ValueKey('vehicle-plate')), findsOneWidget);
  });

  testWidgets('invalid vehicle numbers are rejected without any request', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await tester.enterText(find.byKey(const ValueKey('vehicle-plate')), 'invalid');
    await tester.tap(find.text('등록'));
    await tester.pumpAndSettle();
    expect(find.text('올바른 차량번호를 입력해 주세요.'), findsOneWidget);
    expect(repository.requests, isEmpty);
  });

  testWidgets('registers normalized values and blocks repeated submits', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await tester.enterText(find.byKey(const ValueKey('vehicle-plate')), '123가-4567');
    await tester.enterText(find.byKey(const ValueKey('vehicle-nickname')), ' 내 차 ');
    await tester.tap(find.text('대표 차량으로 등록'));
    await tester.pump();
    await tester.tap(find.text('등록'));
    await tester.pump();
    expect(repository.requests.length, 1);
    expect(repository.requests.single.plateNumber, '123가4567');
    expect(repository.requests.single.nickname, '내 차');
    expect(repository.requests.single.isPrimary, isTrue);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tester.tap(find.text('등록'), warnIfMissed: false);
    expect(repository.requests.length, 1);
    repository.result.complete(_vehicle);
    await tester.pumpAndSettle();
    expect(find.text('123가4567 차량을 등록했어요.'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byKey(const ValueKey('vehicle-plate'))).controller!.text,
      isEmpty);
  });

  testWidgets('shows duplicate error and retains input for retry', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await tester.enterText(find.byKey(const ValueKey('vehicle-plate')), '123가4567');
    await tester.tap(find.text('등록'));
    await tester.pump();
    final request = RequestOptions(path: '/vehicles');
    repository.result.completeError(DioException(
      requestOptions: request,
      response: Response(requestOptions: request, statusCode: 409),
    ));
    await tester.pumpAndSettle();
    expect(find.text('이미 등록된 차량번호입니다.'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byKey(const ValueKey('vehicle-plate'))).controller!.text,
      '123가4567');
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    repository.result = Completer<Vehicle>();
    await tester.tap(find.text('등록'));
    await tester.pump();
    expect(repository.requests.length, 2);
    repository.result.complete(_vehicle);
    await tester.pumpAndSettle();
    expect(find.text('123가4567 차량을 등록했어요.'), findsOneWidget);
  });
}
