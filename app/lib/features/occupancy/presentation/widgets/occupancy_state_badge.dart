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
