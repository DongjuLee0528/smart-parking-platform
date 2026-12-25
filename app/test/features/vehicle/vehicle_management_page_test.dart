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
  final vehicles = <Vehicle>[];
  final pages = <int>[];
  final updates = <(Vehicle, VehicleRegistration)>[];
  final deletions = <Vehicle>[];

  @override
  Future<Vehicle> register(VehicleRegistration registration) {
    requests.add(registration);
    return result.future;
  }

  @override
  Future<VehiclePage> list({int page = 0, int size = 20}) async {
    pages.add(page);
    return VehiclePage(
      items: vehicles.skip(page * size).take(size).toList(),
      page: page, size: size, totalElements: vehicles.length,
    );
  }

  @override
  Future<Vehicle> update(Vehicle vehicle, VehicleRegistration registration) {
    updates.add((vehicle, registration));
    return result.future;
  }

  @override
  Future<void> delete(Vehicle vehicle) async {
    deletions.add(vehicle);
    vehicles.removeWhere((item) => item.id == vehicle.id);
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

  testWidgets('shows current user list and edits the selected vehicle using its version', (tester) async {
    final repository = _Repository()..vehicles.add(_vehicle);
    await _open(tester, repository);
    await tester.pumpAndSettle();
    expect(repository.pages, [0]);
    await tester.ensureVisible(find.byTooltip('123가4567 수정'));
    await tester.tap(find.byTooltip('123가4567 수정'));
    await tester.pumpAndSettle();
    expect(find.text('차량 수정'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byKey(const ValueKey('vehicle-plate'))).controller!.text,
      '123가4567');
    await tester.enterText(find.byKey(const ValueKey('vehicle-plate')), '12가3456');
    await tester.tap(find.text('수정'));
    await tester.pump();
    expect(repository.updates.single.$1.version, _vehicle.version);
    expect(repository.updates.single.$2.plateNumber, '12가3456');
    final updated = Vehicle(
      id: _vehicle.id, plateNumber: '12가3456', nickname: '내 차',
      isPrimary: true, version: 1, createdAt: _vehicle.createdAt,
      updatedAt: _vehicle.updatedAt,
    );
    repository.vehicles
      ..clear()
      ..add(updated);
    repository.result.complete(updated);
    await tester.pumpAndSettle();
    expect(find.text('12가3456 차량을 수정했어요.'), findsOneWidget);
    expect(repository.pages, [0, 0]);
    expect(find.byTooltip('12가3456 수정'), findsOneWidget);
  });

  testWidgets('refreshes the list when an update version is stale without retrying a write', (tester) async {
    final repository = _Repository()..vehicles.add(_vehicle);
    await _open(tester, repository);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('123가4567 수정'));
    await tester.tap(find.byTooltip('123가4567 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pump();
    final request = RequestOptions(path: '/vehicles/vehicle-1');
    final latest = Vehicle(
      id: _vehicle.id, plateNumber: _vehicle.plateNumber,
      nickname: '새 별칭', isPrimary: false, version: 1,
      createdAt: _vehicle.createdAt, updatedAt: _vehicle.updatedAt,
    );
    repository.vehicles
      ..clear()
      ..add(latest);
    repository.result.completeError(DioException(
      requestOptions: request,
      response: Response(requestOptions: request, statusCode: 409,
        data: {'code': 'VERSION_CONFLICT'}),
    ));
    await tester.pumpAndSettle();
    expect(repository.updates.length, 1);
    expect(repository.pages, [0, 0]);
    expect(find.text('차량 정보가 변경됐어요. 최신 차량을 다시 선택해 주세요.'), findsOneWidget);
    final submit = find.widgetWithText(FilledButton, '수정');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.ensureVisible(find.byTooltip('123가4567 수정'));
    await tester.tap(find.byTooltip('123가4567 수정'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    expect(tester.widget<TextFormField>(find.byKey(const ValueKey('vehicle-nickname'))).controller!.text,
      '새 별칭');
    expect(repository.updates.length, 1);
  });

  testWidgets('clears the edit form and refreshes the list if the selected vehicle was deleted elsewhere', (tester) async {
    final repository = _Repository()..vehicles.add(_vehicle);
    await _open(tester, repository);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('123가4567 수정'));
    await tester.tap(find.byTooltip('123가4567 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pump();
    repository.vehicles.clear();
    final request = RequestOptions(path: '/vehicles/vehicle-1');
    repository.result.completeError(DioException(
      requestOptions: request,
      response: Response(requestOptions: request, statusCode: 404,
        data: {'code': 'VEHICLE_NOT_FOUND'}),
    ));
    await tester.pumpAndSettle();
    expect(find.text('차량 수정'), findsNothing);
    expect(find.text('차량 등록'), findsOneWidget);
    expect(find.text('이미 삭제됐거나 접근할 수 없는 차량입니다. 목록을 다시 확인해 주세요.'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byKey(const ValueKey('vehicle-plate'))).controller!.text,
      isEmpty);
    expect(repository.pages, [0, 0]);
    expect(repository.updates.length, 1);
  });

  testWidgets('requires confirmation before deleting and reloads the owned list', (tester) async {
    final repository = _Repository()..vehicles.add(_vehicle);
    await _open(tester, repository);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('123가4567 삭제'));
    await tester.tap(find.byTooltip('123가4567 삭제'));
    await tester.pumpAndSettle();
    expect(find.text('차량 삭제'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(repository.deletions, isEmpty);

    await tester.tap(find.byTooltip('123가4567 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(repository.deletions.single.id, _vehicle.id);
    expect(repository.deletions.single.version, _vehicle.version);
    expect(repository.pages, [0, 0]);
    expect(find.text('123가4567 차량을 삭제했어요.'), findsOneWidget);
    expect(find.byTooltip('123가4567 수정'), findsNothing);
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
