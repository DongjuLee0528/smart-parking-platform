import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../shared/api/api_client.dart';
import '../domain/floor_map_snapshot.dart';
import 'models/floor_map_snapshot_model.dart';

abstract interface class FloorMapApi {
  Future<FloorMapSnapshot> loadSnapshot(String floorId);
  Future<Uint8List> loadDrawing(String floorId);
}

class DioFloorMapApi implements FloorMapApi {
  DioFloorMapApi({Dio? client}) : _client = client ?? apiClient;

  final Dio _client;

  String _path(String floorId) => '/floors/${Uri.encodeComponent(floorId)}/map';

  @override
  Future<FloorMapSnapshot> loadSnapshot(String floorId) async {
    final response = await _client.get<Map<String, dynamic>>(_path(floorId));
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid floor map response');
    }
    final snapshot = FloorMapSnapshotModel.fromJson(data);
    if (snapshot.floorId != floorId) {
      throw const FormatException('Unexpected floor identifier');
    }
    return snapshot;
  }

  @override
  Future<Uint8List> loadDrawing(String floorId) async {
    final response = await _client.get<List<int>>(
      '${_path(floorId)}/drawing',
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Empty floor drawing');
    }
    return Uint8List.fromList(bytes);
  }
}
