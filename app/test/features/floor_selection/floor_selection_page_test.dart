import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/floor_map/data/floor_map_api.dart';
import 'package:smart_parking_app/features/floor_map/domain/floor_map_snapshot.dart';
import 'package:smart_parking_app/features/floor_map/presentation/widgets/parking_space_detail_sheet.dart';
import 'package:smart_parking_app/features/floor_selection/application/floor_selection_controller.dart';
import 'package:smart_parking_app/features/floor_selection/presentation/pages/floor_selection_page.dart';
import 'package:smart_parking_app/features/parking_lot_details/domain/parking_lot_detail.dart';
import 'package:smart_parking_app/features/occupancy/domain/occupancy_state.dart';

class _Api implements FloorMapApi {
  final ids = <String>[];
  final results = <Completer<FloorMapSnapshot>>[];
  final drawings = <String>[];

  @override
  Future<FloorMapSnapshot> loadSnapshot(String floorId) {
    ids.add(floorId);
    final result = Completer<FloorMapSnapshot>();
    results.add(result);
    return result.future;
  }

  @override
  Future<Uint8List> loadDrawing(String floorId) async {
    drawings.add(floorId);
    return Uint8List.fromList([1, 2, 3]);
  }
}

const _floors = [
  ParkingLotFloor(id: 'f1', name: 'B1', floorOrder: -1),
  ParkingLotFloor(id: 'f2', name: 'B2', floorOrder: -2),
];

final _testNow = DateTime.utc(2026, 12, 20, 10, 16);

FloorMapSnapshot _snapshot(String floor, {bool drawing = true}) => FloorMapSnapshot(
  floorId: floor, parkingLotId: 'lot', floorName: floor == 'f1' ? 'B1' : 'B2',
  mapVersion: 1, eventVersion: '0',
  drawing: drawing ? const FloorMapDrawing(
    version: 1, mediaType: 'image/svg+xml', width: 100, height: 100,
  ) : null,
  zones: const [
    FloorMapZone(id: 'a', name: 'A구역'),
    FloorMapZone(id: 'b', name: 'B구역'),
  ],
  spaces: [
    FloorMapSpace(id: '1', zoneId: 'a', number: 'A-01', active: true,
      state: OccupancyState.empty, observedAt: _testNow.subtract(const Duration(minutes: 1))),
    const FloorMapSpace(id: '2', zoneId: 'b', number: 'B-01', active: true,
      state: OccupancyState.unknown),
  ],
);

Future<void> _open(WidgetTester tester, _Api api, {DateTime Function()? now}) => tester.pumpWidget(MaterialApp(
  home: FloorSelectionPage(
    parkingLotId: 'lot', floors: _floors, initialFloorId: 'f1',
    controller: FloorSelectionController(api: api),
    now: now ?? () => _testNow,
  ),
));

void _select(WidgetTester tester, String key, String value) {
  tester.widget<DropdownButton<String>>(find.byKey(ValueKey(key))).onChanged!(value);
}

void main() {
  testWidgets('shows an empty state when no floors are available', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(
      home: FloorSelectionPage(
        parkingLotId: 'lot', floors: const [], initialFloorId: 'f1',
        controller: FloorSelectionController(api: api),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(find.text('선택할 층이 없어요.'), findsOneWidget);
    expect(api.ids, isEmpty);
  });

  testWidgets('loads selected floor and reloads snapshot and drawing for zone and floor changes', (tester) async {
    final api = _Api();
    await _open(tester, api);
    expect(api.ids, ['f1']);
    api.results[0].complete(_snapshot('f1'));
    await tester.pump();
    api.results[1].complete(_snapshot('f1'));
    await tester.pumpAndSettle();
    expect(find.text('조회된 주차면 2개'), findsOneWidget);
    expect(find.text('빈 주차면'), findsOneWidget);
    expect(find.text('상태 미확인 (판단 불가·카메라 장애)'), findsOneWidget);
    expect(api.drawings, ['f1']);

    _select(tester, 'zone-selection', 'a');
    await tester.pump();
    expect(api.ids, ['f1', 'f1', 'f1']);
    expect(find.text('조회된 주차면 2개'), findsNothing);
    api.results[2].complete(_snapshot('f1'));
    await tester.pump();
    api.results[3].complete(_snapshot('f1'));
    await tester.pumpAndSettle();
    expect(api.drawings, ['f1', 'f1']);
    expect(find.text('조회된 주차면 1개'), findsOneWidget);
    expect(find.text('빈 주차면'), findsOneWidget);
    expect(find.text('상태 미확인 (판단 불가·카메라 장애)'), findsNothing);

    _select(tester, 'floor-selection', 'f2');
    await tester.pump();
    expect(api.ids, ['f1', 'f1', 'f1', 'f1', 'f2']);
    api.results[4].complete(_snapshot('f2'));
    await tester.pump();
    api.results[5].complete(_snapshot('f2'));
    await tester.pumpAndSettle();
    expect(find.text('B2 주차면 도면'), findsOneWidget);
    expect(find.text('조회된 주차면 2개'), findsOneWidget);
    expect(api.drawings.last, 'f2');
  });

  testWidgets('ignores previous floor responses after a rapid floor switch', (tester) async {
    final api = _Api();
    await _open(tester, api);
    _select(tester, 'floor-selection', 'f2');
    await tester.pump();
    api.results[1].complete(_snapshot('f2', drawing: false));
    await tester.pumpAndSettle();
    expect(find.text('B2 주차면 도면'), findsOneWidget);
    expect(find.text('도면 정보 미확인'), findsOneWidget);
    api.results[0].complete(_snapshot('f1'));
    await tester.pump();
    api.results[2].complete(_snapshot('f1'));
    await tester.pumpAndSettle();
    expect(find.text('B2 주차면 도면'), findsOneWidget);
    expect(find.text('도면 정보 미확인'), findsOneWidget);
    expect(find.text('이 도면 형식은 현재 미리보기를 지원하지 않아요.'), findsNothing);
  });

  testWidgets('shows only active spaces and their states even without a drawing', (tester) async {
    final api = _Api();
    await _open(tester, api);
    api.results[0].complete(FloorMapSnapshot(
      floorId: 'f1', parkingLotId: 'lot', floorName: 'B1',
      mapVersion: 1, eventVersion: null, zones: [],
      spaces: [
        FloorMapSpace(id: 'occupied', zoneId: 'a', number: 'A-01',
          active: true, state: OccupancyState.occupied, observedAt: _testNow),
        FloorMapSpace(id: 'empty', zoneId: 'a', number: 'A-02',
          active: true, state: OccupancyState.empty, observedAt: _testNow),
        const FloorMapSpace(id: 'unknown', zoneId: 'a', number: 'A-03',
          active: true, state: OccupancyState.unknown),
        const FloorMapSpace(id: 'inactive', zoneId: 'a', number: 'A-04',
          active: false, state: OccupancyState.unknown),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.text('도면 정보 미확인'), findsOneWidget);
    expect(find.text('조회된 주차면 3개'), findsOneWidget);
    expect(find.text('주차 중'), findsOneWidget);
    expect(find.text('빈 주차면'), findsOneWidget);
    expect(find.text('상태 미확인 (판단 불가·카메라 장애)'), findsOneWidget);
    expect(find.text('A-04'), findsNothing);
  });

  testWidgets('opens details for the selected space and clears previous selection', (tester) async {
    final api = _Api();
    final observed = DateTime.utc(2026, 12, 20, 10, 15, 30);
    await _open(tester, api);
    api.results[0].complete(FloorMapSnapshot(
      floorId: 'f1', parkingLotId: 'lot', floorName: 'B1',
      mapVersion: 1, eventVersion: null, zones: const [],
      spaces: [
        FloorMapSpace(id: 'first', zoneId: 'a', number: 'A-01',
          active: true, state: OccupancyState.occupied,
          type: ParkingSpaceType.electric, observedAt: observed),
        const FloorMapSpace(id: 'second', zoneId: 'a', number: 'A-02',
          active: true, state: OccupancyState.unknown),
      ],
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A-01'));
    await tester.pumpAndSettle();

    final sheet = find.byType(ParkingSpaceDetailSheet);
    Finder inSheet(String text) => find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('주차면 상세'), findsOneWidget);
    expect(inSheet('A-01'), findsOneWidget);
    expect(inSheet('전기차'), findsOneWidget);
    expect(inSheet('주차 중'), findsOneWidget);
    final time = observed.toLocal().toIso8601String().substring(0, 19).replaceAll('T', ' ');
    expect(inSheet(time), findsOneWidget);

    await tester.tap(inSheet('닫기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A-02'));
    await tester.pumpAndSettle();
    expect(inSheet('A-02'), findsOneWidget);
    expect(inSheet('유형 미확인'), findsOneWidget);
    expect(inSheet('갱신 시각 미확인'), findsOneWidget);
    expect(inSheet('상태 미확인 (판단 불가·카메라 장애)'), findsOneWidget);
    expect(inSheet('A-01'), findsNothing);
    expect(inSheet(time), findsNothing);
  });

  testWidgets('updates an open space warning when its observation expires', (tester) async {
    final api = _Api();
    var now = _testNow;
    await _open(tester, api, now: () => now);
    api.results[0].complete(FloorMapSnapshot(
      floorId: 'f1', parkingLotId: 'lot', floorName: 'B1',
      mapVersion: 1, eventVersion: null, zones: const [],
      spaces: [
        FloorMapSpace(id: 'empty', zoneId: 'a', number: 'A-01',
          active: true, state: OccupancyState.empty,
          observedAt: now.subtract(floorObservationMaxAge - const Duration(minutes: 1))),
      ],
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A-01'));
    await tester.pumpAndSettle();

    final sheet = find.byType(ParkingSpaceDetailSheet);
    final emptyWarning = find.descendant(of: sheet,
      matching: find.textContaining('실제 주차한 주차면이 맞는지 다시 확인'));
    final unknownWarning = find.descendant(of: sheet,
      matching: find.textContaining('자동 판단을 신뢰할 수 없으니'));
    expect(emptyWarning, findsOneWidget);
    expect(unknownWarning, findsNothing);

    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(emptyWarning, findsNothing);
    expect(unknownWarning, findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('마지막 관측 정보 · 현재 상태 미확인')),
      findsOneWidget);
    await tester.tap(find.descendant(of: sheet, matching: find.text('닫기')));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  testWidgets('shows failure and retries the current floor', (tester) async {
    final api = _Api();
    await _open(tester, api);
    api.results[0].completeError(StateError('network'));
    await tester.pumpAndSettle();
    expect(find.text('도면 및 주차면 정보를 가져오지 못했어요.'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    await tester.pump();
    expect(api.ids, ['f1', 'f1']);
    api.results[1].complete(_snapshot('f1', drawing: false));
    await tester.pumpAndSettle();
    expect(find.text('도면 정보 미확인'), findsOneWidget);
  });
}
