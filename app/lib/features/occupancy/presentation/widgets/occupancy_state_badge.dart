import 'package:flutter/material.dart';

import '../../domain/occupancy_state.dart';

extension OccupancyStateAppearance on OccupancyState {
  Color get color => switch (this) {
    OccupancyState.occupied => const Color(0xFFB71C1C),
    OccupancyState.empty => const Color(0xFF1B5E20),
    OccupancyState.unknown => const Color(0xFF616161),
  };

  IconData get icon => switch (this) {
    OccupancyState.occupied => Icons.directions_car,
    OccupancyState.empty => Icons.crop_square,
    OccupancyState.unknown => Icons.warning_amber_rounded,
  };

  String get label => switch (this) {
    OccupancyState.occupied => '주차 중',
    OccupancyState.empty => '빈 주차면',
    OccupancyState.unknown => '상태 미확인 (판단 불가·카메라 장애)',
  };
}

class OccupancyStateBadge extends StatelessWidget {
  const OccupancyStateBadge({super.key, required this.state});

  final OccupancyState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(state.icon, color: state.color, size: 20),
        const SizedBox(width: 8),
        Flexible(child: Text(state.label)),
      ],
    );
  }
}

class OccupancyStateLegend extends StatelessWidget {
  const OccupancyStateLegend({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 8,
    children: const [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.crop_square, color: Color(0xFF1B5E20), size: 20),
        SizedBox(width: 4), Text('초록 · 비어 있음'),
      ]),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.directions_car, color: Color(0xFFB71C1C), size: 20),
        SizedBox(width: 4), Text('빨강 · 주차 중'),
      ]),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.warning_amber_rounded, color: Color(0xFF616161), size: 20),
        SizedBox(width: 4), Text('회색 · 확인 불가'),
      ]),
    ],
  );
}
