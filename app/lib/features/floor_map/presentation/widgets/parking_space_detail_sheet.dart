import 'package:flutter/material.dart';

import '../../../occupancy/domain/occupancy_state.dart';
import '../../../occupancy/presentation/widgets/occupancy_state_badge.dart';
import '../../domain/floor_map_snapshot.dart';

class ParkingSpaceDetailSheet extends StatelessWidget {
  const ParkingSpaceDetailSheet({super.key, required this.space, this.unconfirmed = false});

  final FloorMapSpace space;
  final bool unconfirmed;

  String get _typeLabel => switch (space.type) {
    ParkingSpaceType.general => '일반',
    ParkingSpaceType.disabled => '장애인 전용',
    ParkingSpaceType.electric => '전기차',
    ParkingSpaceType.compact => '경차',
    ParkingSpaceType.unknown => '유형 미확인',
  };

  String get _observedAtLabel {
    final time = space.observedAt?.toLocal();
    if (time == null) return '갱신 시각 미확인';
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${twoDigits(time.month)}-${twoDigits(time.day)} '
        '${twoDigits(time.hour)}:${twoDigits(time.minute)}:${twoDigits(time.second)}';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('주차면 상세', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            const Text('주차면 번호'),
            Text(space.number, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            const Text('주차면 유형'),
            Text(_typeLabel),
            const SizedBox(height: 16),
            const Text('현재 상태'),
            OccupancyStateBadge(state: unconfirmed ? OccupancyState.unknown : space.state),
            if (unconfirmed) const Text('마지막 관측 정보 · 현재 상태 미확인'),
            const SizedBox(height: 16),
            const Text('마지막 갱신 시각'),
            Text(_observedAtLabel),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('닫기'),
            ),
          ],
        ),
      ),
    );
  }
}
