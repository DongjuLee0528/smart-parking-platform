import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/features/floor_map/data/floor_map_api.dart';
import 'package:smart_parking_app/features/floor_map/data/models/floor_map_snapshot_model.dart';
import 'package:smart_parking_app/features/floor_map/domain/floor_map_snapshot.dart';
import 'package:smart_parking_app/features/occupancy/domain/occupancy_state.dart';
import 'package:smart_parking_app/features/floor_selection/application/floor_selection_controller.dart';

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  String floor = 'floor-1';
  String lot = 'lot-1';
  bool drawing = true;
  String? eventVersion = '0';
  int snapshotReads = 0;
  int? laterMapVersion;
  int? laterDrawingVersion;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    requests.add(options);
    if (options.uri.path.endsWith('/drawing')) {
      return ResponseBody.fromBytes([1, 2, 3], 200, headers: {
        Headers.contentTypeHeader: ['image/png'],
      });
    }
    snapshotReads++;
    final mapVersion = snapshotReads > 1 ? laterMapVersion ?? 3 : 3;
    final drawingVersion = snapshotReads > 1 ? laterDrawingVersion ?? 3 : 3;
    final eventJson = eventVersion == null ? 'null' : '"$eventVersion"';
    final drawingJson = drawing
        ? '{"version":$drawingVersion,"url":"/api/v1/floors/floor-1/map/drawing","mediaType":"image/png","width":100,"height":120}'
        : 'null';
    return ResponseBody.fromString(
      '{"data":{"floorId":"$floor","parkingLotId":"$lot","floorName":"B1","mapVersion":$mapVersion,"eventVersion":$eventJson,"drawing":$drawingJson,"zones":[{"id":"zone-1","name":"Zone A"}],"spaces":[{"id":"space-1","zoneId":"zone-1","spaceNumber":"A-01","active":true,"state":"EMPTY","type":"GENERAL","mapPolygon":[{"x":0.1,"y":0.2},{"x":0.4,"y":0.2},{"x":0.4,"y":0.5}],"confidence":0.9,"observedAt":null}]}}',
      200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late Dio dio;
  late FloorSelectionController controller;

  setUp(() {
    adapter = _Adapter();
    dio = Dio(BaseOptions(baseUrl: 'https://service.example/api/v1'));
    dio.httpClientAdapter = adapter;
    controller = FloorSelectionController(api: DioFloorMapApi(client: dio));
  });

  tearDown(() => dio.close());

  test('loads the selected floor snapshot and drawing with the real API paths', () async {
    final result = await controller.load('lot-1', 'floor-1');
    expect(adapter.requests.map((item) => item.uri.path), [
      '/api/v1/floors/floor-1/map',
      '/api/v1/floors/floor-1/map/drawing',
      '/api/v1/floors/floor-1/map',
    ]);
    expect(result.snapshot.floorId, 'floor-1');
    expect(result.snapshot.mapVersion, 3);
    expect(result.snapshot.drawing!.width, 100);
    expect(result.snapshot.zones.single.id, 'zone-1');
    final space = result.snapshot.spaces.single;
    expect(space.state, OccupancyState.empty);
    expect(space.type, ParkingSpaceType.general);
    expect(space.observedAt, isNull);
    expect(space.mapPolygon.length, 3);
    expect(space.mapPolygon.first.x, 0.1);
    expect(space.mapPolygon.first.y, 0.2);
    expect(result.drawingBytes, [1, 2, 3]);
  });

  test('maps occupancy states and excludes invalid polygon coordinates', () {
    final snapshot = FloorMapSnapshotModel.fromJson({
      'floorId': 'floor-1', 'parkingLotId': 'lot-1', 'floorName': 'B1',
      'mapVersion': 3, 'eventVersion': null, 'zones': [], 'spaces': [
        for (final state in ['OCCUPIED', 'EMPTY', 'UNKNOWN', 'CAMERA_OFFLINE'])
          {
            'id': state, 'zoneId': 'zone', 'spaceNumber': state,
            'active': true, 'state': state,
            'mapPolygon': [
              {'x': 0.1, 'y': 0.2}, {'x': 0.5, 'y': 0.2},
              {'x': state == 'UNKNOWN' ? 1.1 : 0.5, 'y': 0.5},
            ],
          },
      ],
    });
    expect(snapshot.spaces.map((space) => space.state), [
      OccupancyState.occupied, OccupancyState.empty,
      OccupancyState.unknown, OccupancyState.unknown,
    ]);
    expect(snapshot.spaces[0].mapPolygon.length, 3);
    expect(snapshot.spaces[2].mapPolygon, isEmpty);
  });

  test('maps parking space types and nullable observation timestamps', () {
    final snapshot = FloorMapSnapshotModel.fromJson({
      'floorId': 'floor-1', 'parkingLotId': 'lot-1', 'floorName': 'B1',
      'mapVersion': 3, 'eventVersion': null, 'zones': [],
      'spaces': [
        for (final type in ['GENERAL', 'DISABLED', 'ELECTRIC', 'COMPACT', 'OTHER'])
          {
            'id': type, 'zoneId': 'zone', 'spaceNumber': type,
            'active': true, 'state': 'UNKNOWN', 'type': type,
            'observedAt': type == 'GENERAL' ? '2026-12-20T10:15:30Z'
                : type == 'OTHER' ? 'invalid' : null,
          },
      ],
    });
    expect(snapshot.spaces.map((space) => space.type), [
      ParkingSpaceType.general, ParkingSpaceType.disabled,
      ParkingSpaceType.electric, ParkingSpaceType.compact, ParkingSpaceType.unknown,
    ]);
    expect(snapshot.spaces.first.observedAt, DateTime.utc(2026, 12, 20, 10, 15, 30));
    expect(snapshot.spaces.skip(1).every((space) => space.observedAt == null), isTrue);
  });

  test('accepts null event version when a floor has no events', () async {
    adapter.eventVersion = null;
    final result = await controller.load('lot-1', 'floor-1');
    expect(result.snapshot.eventVersion, isNull);
    expect(result.snapshot.zones.single.id, 'zone-1');
  });

  test('rejects a drawing version change between snapshot and download', () async {
    adapter.laterDrawingVersion = 4;
    await expectLater(controller.load('lot-1', 'floor-1'), throwsFormatException);
    expect(adapter.requests.length, 3);
  });

  test('rejects map layout changes during drawing download', () async {
    adapter.laterMapVersion = 4;
    await expectLater(controller.load('lot-1', 'floor-1'), throwsFormatException);
    expect(adapter.requests.length, 3);
  });

  test('does not request absent drawing and rejects mismatched lot or floor', () async {
    adapter.drawing = false;
    final result = await controller.load('lot-1', 'floor-1');
    expect(result.drawingBytes, isNull);
    expect(adapter.requests.length, 1);
    adapter.lot = 'different-lot';
    await expectLater(controller.load('lot-1', 'floor-1'), throwsFormatException);
    adapter.lot = 'lot-1';
    adapter.floor = 'different-floor';
    await expectLater(controller.load('lot-1', 'floor-1'), throwsFormatException);
  });
}
