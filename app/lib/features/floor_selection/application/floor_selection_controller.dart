import 'dart:typed_data';

import '../../floor_map/data/floor_map_api.dart';
import '../../floor_map/domain/floor_map_snapshot.dart';

class FloorSelectionResult {
  const FloorSelectionResult({required this.snapshot, this.drawingBytes});

  final FloorMapSnapshot snapshot;
  final Uint8List? drawingBytes;
}

class FloorSelectionController {
  FloorSelectionController({FloorMapApi? api}) : _api = api ?? DioFloorMapApi();

  final FloorMapApi _api;

  Future<FloorSelectionResult> load(String parkingLotId, String floorId) async {
    final snapshot = await _api.loadSnapshot(floorId);
    _validateIdentity(snapshot, parkingLotId, floorId);
    final drawing = snapshot.drawing;
    if (drawing == null) return FloorSelectionResult(snapshot: snapshot);

    final bytes = await _api.loadDrawing(floorId);
    final latest = await _api.loadSnapshot(floorId);
    _validateIdentity(latest, parkingLotId, floorId);
    if (latest.mapVersion != snapshot.mapVersion ||
        latest.drawing?.version != drawing.version) {
      throw const FormatException('Floor map changed while loading the drawing');
    }
    return FloorSelectionResult(snapshot: latest, drawingBytes: bytes);
  }

  void _validateIdentity(FloorMapSnapshot snapshot, String parkingLotId, String floorId) {
    if (snapshot.parkingLotId != parkingLotId || snapshot.floorId != floorId) {
      throw const FormatException('Unexpected parking lot or floor identifier');
    }
  }
}
