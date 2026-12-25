import 'package:flutter/material.dart';

import '../../floor_selection/application/floor_selection_controller.dart';
import '../../floor_selection/presentation/pages/floor_selection_page.dart';
import '../../parking_lot_details/domain/parking_lot_detail.dart';
import '../data/floor_map_api.dart';

class FloorMapPage extends StatelessWidget {
  const FloorMapPage({
    super.key,
    this.parkingLotId,
    this.parkingLotName,
    this.floorId,
    this.floorName,
    this.floors = const [],
    this.api,
  });

  final String? parkingLotId;
  final String? parkingLotName;
  final String? floorId;
  final String? floorName;
  final List<ParkingLotFloor> floors;
  final FloorMapApi? api;

  @override
  Widget build(BuildContext context) {
    final lotId = parkingLotId;
    final selectedFloor = floorId;
    if (lotId == null || selectedFloor == null) {
      return Scaffold(
        appBar: AppBar(title: Text(floorName == null ? '주차면 도면' : '$floorName 주차면 도면')),
        body: const Center(child: Text('도면 정보 미확인')),
      );
    }
    return FloorSelectionPage(
      parkingLotId: lotId,
      parkingLotName: parkingLotName,
      initialFloorId: selectedFloor,
      floors: floors.isEmpty
          ? [ParkingLotFloor(id: selectedFloor, name: floorName ?? '선택한 층', floorOrder: 0)]
          : floors,
      controller: FloorSelectionController(api: api),
    );
  }
}
