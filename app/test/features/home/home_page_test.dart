import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/home/presentation/home_page.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/presentation/nearby_parking_lot_search_page.dart';
import 'package:smart_parking_app/features/occupancy/domain/occupancy_state.dart';
import 'package:smart_parking_app/features/saved_parking_location/domain/entities/saved_parking_location_snapshot.dart';
import 'package:smart_parking_app/features/saved_parking_location/domain/saved_parking_location.dart';

import '../../helpers/fake_auth.dart';

void main() {
  testWidgets('shows an empty location and opens the existing search', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = FakeAuth(signedIn: true);
    addTearDown(auth.changes.close);
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(auth: auth, loadActiveLocation: () async => null),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('아직 저장된 위치가 없어요'), findsOneWidget);
    await tester.tap(find.text('지역·주차장 검색'));
    await tester.pumpAndSettle();
    expect(find.byType(NearbyParkingLotSearchPage), findsOneWidget);
  });

  testWidgets('shows only the saved location returned for the active user', (
    tester,
  ) async {
    final auth = FakeAuth(signedIn: true);
    addTearDown(auth.changes.close);
    final location = SavedParkingLocation(
      id: 'saved',
      vehicleId: 'vehicle',
      parkingSpaceId: 'space',
      savedAt: DateTime.utc(2026),
      snapshot: const SavedParkingLocationSnapshot(
        parkingLotId: 'lot',
        parkingLotName: '실제 저장 주차장',
        floorId: 'floor',
        floorName: '지하 2층',
        zoneId: 'zone',
        zoneName: 'A구역',
        spaceNumber: 'A-12',
        plateNumber: null,
        occupancyState: OccupancyState.unknown,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(auth: auth, loadActiveLocation: () async => location),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('실제 저장 주차장'), findsOneWidget);
    expect(find.text('지하 2층 · A구역 · A-12'), findsOneWidget);
    expect(find.text('아직 저장된 위치가 없어요'), findsNothing);
  });
}
