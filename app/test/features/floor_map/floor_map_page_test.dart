import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/floor_map/domain/floor_map_snapshot.dart';
import 'package:smart_parking_app/features/floor_map/presentation/widgets/parking_space_detail_sheet.dart';
import 'package:smart_parking_app/features/floor_map/presentation/widgets/parking_space_marker.dart';
import 'package:smart_parking_app/features/occupancy/domain/occupancy_state.dart';
import 'package:smart_parking_app/features/occupancy/presentation/widgets/occupancy_state_badge.dart';

void main() {
  test('treats an observation as stale at the age boundary', () {
    final now = DateTime.utc(2026, 12, 20, 10, 16);
    final space = FloorMapSpace(id: 'car', zoneId: 'a', number: 'A-01',
      active: true, state: OccupancyState.occupied,
      observedAt: now.subtract(floorObservationMaxAge));
    const missing = FloorMapSpace(id: 'missing', zoneId: 'a', number: 'A-02',
      active: true, state: OccupancyState.unknown);

    expect(space.isObservationStaleAt(now.subtract(const Duration(seconds: 1))), isFalse);
    expect(space.isObservationStaleAt(now), isTrue);
    expect(missing.isObservationStaleAt(now), isFalse);
  });

  testWidgets('marks an unconfirmed space as unknown on the map and in details', (tester) async {
    const space = FloorMapSpace(id: 'car', zoneId: 'a', number: 'A-01',
      active: true, state: OccupancyState.occupied, mapPolygon: [
        FloorMapPoint(x: 0.1, y: 0.1), FloorMapPoint(x: 0.4, y: 0.1),
        FloorMapPoint(x: 0.4, y: 0.4),
      ]);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [
      SizedBox(width: 200, height: 100, child: ParkingSpaceOverlay(
        spaces: [space], unconfirmedSpaceIds: {'car'},
      )),
      ParkingSpaceDetailSheet(space: space, unconfirmed: true),
    ]))));

    expect(tester.widget<Icon>(find.byIcon(Icons.warning_amber_rounded).first).color,
      const Color(0xFF616161));
    expect(find.text('마지막 관측 정보 · 현재 상태 미확인'), findsOneWidget);
    expect(find.textContaining('자동 판단을 신뢰할 수 없으니'), findsOneWidget);
    expect(find.text('상태 미확인 (판단 불가·카메라 장애)'), findsOneWidget);
  });

  testWidgets('warns according to the selected space and observation confidence', (tester) async {
    Future<void> showSpace(OccupancyState state, {bool unconfirmed = false}) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body:
        ParkingSpaceDetailSheet(
          space: FloorMapSpace(id: 'car', zoneId: 'a', number: 'A-01',
            active: true, state: state),
          unconfirmed: unconfirmed,
        ),
      )));
    }

    final emptyWarning = find.textContaining('실제 주차한 주차면이 맞는지 다시 확인');
    final unknownWarning = find.textContaining('자동 판단을 신뢰할 수 없으니');

    await showSpace(OccupancyState.empty);
    expect(emptyWarning, findsOneWidget);
    expect(unknownWarning, findsNothing);

    await showSpace(OccupancyState.unknown);
    expect(emptyWarning, findsNothing);
    expect(unknownWarning, findsOneWidget);

    await showSpace(OccupancyState.empty, unconfirmed: true);
    expect(emptyWarning, findsNothing);
    expect(unknownWarning, findsOneWidget);

    await showSpace(OccupancyState.occupied);
    expect(emptyWarning, findsNothing);
    expect(unknownWarning, findsNothing);
  });

  testWidgets('uses the required colors, icons, and readable labels', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: Column(children: [
        OccupancyStateBadge(state: OccupancyState.occupied),
        OccupancyStateBadge(state: OccupancyState.empty),
        OccupancyStateBadge(state: OccupancyState.unknown),
      ]),
    )));
    expect(tester.widget<Icon>(find.byIcon(Icons.directions_car)).color,
      const Color(0xFFB71C1C));
    expect(tester.widget<Icon>(find.byIcon(Icons.crop_square)).color,
      const Color(0xFF1B5E20));
    expect(tester.widget<Icon>(find.byIcon(Icons.warning_amber_rounded)).color,
      const Color(0xFF616161));
    expect(find.text('주차 중'), findsOneWidget);
    expect(find.text('빈 주차면'), findsOneWidget);
    expect(find.text('상태 미확인 (판단 불가·카메라 장애)'), findsOneWidget);
  });

  testWidgets('selects active spaces from polygon and marker taps only', (tester) async {
    final selected = <String>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: Center(child: SizedBox(width: 200, height: 100,
        child: ParkingSpaceOverlay(
          onSpaceSelected: (space) => selected.add(space.id),
          spaces: const [
            FloorMapSpace(id: 'car', zoneId: 'a', number: 'A-01',
              active: true, state: OccupancyState.occupied, mapPolygon: [
                FloorMapPoint(x: 0.1, y: 0.1), FloorMapPoint(x: 0.4, y: 0.1),
                FloorMapPoint(x: 0.4, y: 0.4), FloorMapPoint(x: 0.1, y: 0.4),
              ]),
            FloorMapSpace(id: 'inactive', zoneId: 'a', number: 'A-02',
              active: false, state: OccupancyState.empty, mapPolygon: [
                FloorMapPoint(x: 0.6, y: 0.6), FloorMapPoint(x: 0.9, y: 0.6),
                FloorMapPoint(x: 0.9, y: 0.9), FloorMapPoint(x: 0.6, y: 0.9),
              ]),
          ],
        ),
      )),
    )));
    final origin = tester.getTopLeft(find.byType(ParkingSpaceOverlay));
    await tester.tapAt(origin + const Offset(22, 12));
    await tester.tap(find.byKey(const ValueKey('parking-space-car')));
    await tester.tapAt(origin + const Offset(150, 75));
    await tester.tapAt(origin + const Offset(150, 20));
    expect(selected, ['car', 'car']);
  });

  testWidgets('positions valid markers using normalized drawing coordinates', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: Center(child: SizedBox(width: 200, height: 100,
        child: ParkingSpaceOverlay(spaces: [
          FloorMapSpace(id: 'car', zoneId: 'a', number: 'A-01',
            active: true, state: OccupancyState.occupied, mapPolygon: [
              FloorMapPoint(x: 0.1, y: 0.1), FloorMapPoint(x: 0.4, y: 0.1),
              FloorMapPoint(x: 0.4, y: 0.4), FloorMapPoint(x: 0.1, y: 0.4),
            ]),
          FloorMapSpace(id: 'inactive', zoneId: 'a', number: 'A-02',
            active: false, state: OccupancyState.empty, mapPolygon: [
              FloorMapPoint(x: 0.6, y: 0.6), FloorMapPoint(x: 0.9, y: 0.6),
              FloorMapPoint(x: 0.9, y: 0.9),
            ]),
          FloorMapSpace(id: 'no-polygon', zoneId: 'a', number: 'A-03',
            active: true, state: OccupancyState.unknown),
        ]),
      )),
    )));
    final overlayOrigin = tester.getTopLeft(find.byType(ParkingSpaceOverlay));
    final marker = find.byKey(const ValueKey('parking-space-car'));
    expect(tester.getCenter(marker) - overlayOrigin, const Offset(50, 25));
    expect(find.byKey(const ValueKey('parking-space-inactive')), findsNothing);
    expect(find.byKey(const ValueKey('parking-space-no-polygon')), findsNothing);
    expect(find.byType(ParkingSpaceMarker), findsOneWidget);
    expect(find.byIcon(Icons.directions_car), findsOneWidget);
  });
}
