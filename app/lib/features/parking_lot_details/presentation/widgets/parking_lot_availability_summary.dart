import 'package:flutter/material.dart';

import '../../domain/parking_lot_detail.dart';

class ParkingLotAvailabilitySummary extends StatelessWidget {
  const ParkingLotAvailabilitySummary({super.key, required this.availability});

  final ParkingLotAvailability? availability;

  @override
  Widget build(BuildContext context) {
    final data = availability;
    if (data == null || data.knownSpaces == 0) {
      return const Text('잔여 주차면 정보 미확인');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('잔여 ${data.availableSpaces}면 / 전체 ${data.totalSpaces}면'),
        if (data.knownSpaces < data.totalSpaces)
          Text('${data.knownSpaces}면의 상태 확인됨'),
      ],
    );
  }
}
