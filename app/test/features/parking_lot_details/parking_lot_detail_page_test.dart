import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/floor_map/data/floor_map_api.dart';
import 'package:smart_parking_app/features/floor_map/domain/floor_map_snapshot.dart';
import 'package:smart_parking_app/features/floor_map/presentation/floor_map_page.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/domain/parking_lot_summary.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/presentation/widgets/nearby_parking_lot_list.dart';
import 'package:smart_parking_app/features/parking_lot_details/data/parking_lot_detail_api.dart';
import 'package:smart_parking_app/features/parking_lot_details/domain/parking_lot_detail.dart';
import 'package:smart_parking_app/features/parking_lot_details/presentation/parking_lot_detail_page.dart';

const _summary = ParkingLotSummary(
  id: 'lot', name: '테스트 주차장', address: '서울 강남구',
  latitude: 37.5, longitude: 127, distanceMeters: 120, realtimeAvailable: true,
);
const _availability = ParkingLotAvailability(
  availableSpaces: 2, knownSpaces: 5, totalSpaces: 10, confidence: 0.9,
);
const _detail = ParkingLotDetail(
  id: 'lot', name: '테스트 주차장', address: '서울 강남구',
  operatingHours: '09:00-18:00', feeInformation: '시간당 3,000원',
  availability: _availability,
  floors: [
    ParkingLotFloor(id: 'floor', name: 'B1', floorOrder: -1, availability: _availability),
  ],
);

class _DetailApi implements ParkingLotDetailApi {
  final first = Completer<ParkingLotDetail>();
  final retry = Completer<ParkingLotDetail>();
  final ids = <String>[];

  @override
  Future<ParkingLotDetail> load(String lotId) {
    ids.add(lotId);
    return ids.length == 1 ? first.future : retry.future;
  }
}

class _FloorApi implements FloorMapApi {
  final ids = <String>[];

  @override
  Future<FloorMapSnapshot> loadSnapshot(String floorId) async {
    ids.add(floorId);
    return FloorMapSnapshot(
      floorId: floorId, parkingLotId: 'lot', floorName: 'B1',
      mapVersion: 0, eventVersion: '0', zones: [], spaces: [],
    );
  }

  @override
  Future<Uint8List> loadDrawing(String floorId) async {
    throw StateError('No drawing expected');
  }
}

void main() {
  testWidgets('renders detail and opens selected floor using its IDs', (tester) async {
    final floorApi = _FloorApi();
    await tester.pumpWidget(MaterialApp(home: ParkingLotDetailPage(
      summary: _summary, detail: _detail, floorMapApi: floorApi,
    )));
    expect(find.text('서울 강남구'), findsOneWidget);
    expect(find.text('거리 120 m'), findsOneWidget);
    expect(find.text('09:00-18:00'), findsOneWidget);
    expect(find.text('시간당 3,000원'), findsOneWidget);
    expect(find.text('잔여 2면 / 전체 10면'), findsNWidgets(2));
    expect(find.text('5면의 상태 확인됨'), findsNWidgets(2));
    await tester.ensureVisible(find.text('B1'));
    await tester.tap(find.text('B1'));
    await tester.pumpAndSettle();
    final page = tester.widget<FloorMapPage>(find.byType(FloorMapPage));
    expect(page.parkingLotId, 'lot');
    expect(page.floorId, 'floor');
    expect(floorApi.ids, ['floor']);
    expect(find.text('B1 주차면 도면'), findsOneWidget);
  });

  testWidgets('missing data is displayed as unknown and never as zero availability', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ParkingLotDetailPage(summary: _summary)));
    expect(find.text('잔여 주차면 정보 미확인'), findsOneWidget);
    expect(find.text('층별 정보 미확인'), findsOneWidget);
    expect(find.text('정보 미확인'), findsNWidgets(2));
  });

  testWidgets('loading and error states show status and retry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(const MaterialApp(home: ParkingLotDetailPage(summary: _summary, loading: true)));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pumpWidget(MaterialApp(home: ParkingLotDetailPage(
      summary: _summary, error: '조회 실패', onRetry: () => retries++,
    )));
    expect(find.text('조회 실패'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    expect(retries, 1);
  });

  testWidgets('selecting a search result loads the selected lot and renders its details', (tester) async {
    final api = _DetailApi();
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: NearbyParkingLotList(items: const [_summary], detailApi: api),
    )));
    await tester.tap(find.text('테스트 주차장'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.ids, ['lot']);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    api.first.complete(_detail);
    await tester.pumpAndSettle();
    expect(find.text('주차장 상세'), findsOneWidget);
    expect(find.text('09:00-18:00'), findsOneWidget);
    expect(tester.widget<ParkingLotDetailPage>(find.byType(ParkingLotDetailPage)).summary.id, 'lot');
  });

  testWidgets('detail load failure permits retry with the same selected identifier', (tester) async {
    final api = _DetailApi();
    await tester.pumpWidget(MaterialApp(home: ParkingLotDetailLoaderPage(summary: _summary, api: api)));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    api.first.completeError(StateError('network failure'));
    await tester.pumpAndSettle();
    expect(find.text('주차장 상세 정보를 확인하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    await tester.pump();
    expect(api.ids, ['lot', 'lot']);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    api.retry.complete(_detail);
    await tester.pumpAndSettle();
    expect(find.text('시간당 3,000원'), findsOneWidget);
  });
}
