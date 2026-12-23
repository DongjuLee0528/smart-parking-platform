import 'dart:async';

import 'package:flutter/material.dart';

import '../../../occupancy/domain/occupancy_state.dart';
import '../../../occupancy/presentation/widgets/occupancy_state_badge.dart';
import '../../domain/floor_map_snapshot.dart';

class ParkingSpaceDetailSheet extends StatefulWidget {
  const ParkingSpaceDetailSheet({
    super.key,
    required this.space,
    this.unconfirmed = false,
    this.onSave,
    this.now,
  });

  final FloorMapSpace space;
  final bool unconfirmed;
  final VoidCallback? onSave;
  final DateTime Function()? now;

  @override
  State<ParkingSpaceDetailSheet> createState() => _ParkingSpaceDetailSheetState();
}

class _ParkingSpaceDetailSheetState extends State<ParkingSpaceDetailSheet> {
  Timer? _freshnessTimer;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    final observedAt = widget.space.observedAt;
    if (observedAt == null || widget.unconfirmed) return;
    final remaining = observedAt.add(floorObservationMaxAge)
        .difference(widget.now?.call() ?? DateTime.now());
    if (remaining <= Duration.zero) {
      _expired = true;
    } else {
      _freshnessTimer = Timer(remaining, () {
        if (mounted) setState(() => _expired = true);
      });
    }
  }

  @override
  void dispose() {
    _freshnessTimer?.cancel();
    super.dispose();
  }

  String get _typeLabel => switch (widget.space.type) {
    ParkingSpaceType.general => '일반',
    ParkingSpaceType.disabled => '장애인 전용',
    ParkingSpaceType.electric => '전기차',
    ParkingSpaceType.compact => '경차',
    ParkingSpaceType.unknown => '유형 미확인',
  };

  String get _observedAtLabel {
    final time = widget.space.observedAt?.toLocal();
    if (time == null) return '갱신 시각 미확인';
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${twoDigits(time.month)}-${twoDigits(time.day)} '
        '${twoDigits(time.hour)}:${twoDigits(time.minute)}:${twoDigits(time.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final space = widget.space;
    final unconfirmed = widget.unconfirmed || _expired;
    final state = unconfirmed ? OccupancyState.unknown : space.state;
    final warning = switch (state) {
      OccupancyState.empty => '빈 주차면으로 확인됐어요. 실제 주차한 주차면이 맞는지 다시 확인해 주세요.',
      OccupancyState.unknown => '주차면 상태를 확인할 수 없어요. 자동 판단을 신뢰할 수 없으니 실제 주차면을 직접 확인해 주세요.',
      OccupancyState.occupied => null,
    };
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
            OccupancyStateBadge(state: state),
            if (unconfirmed) const Text('마지막 관측 정보 · 현재 상태 미확인'),
            if (warning != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(warning),
              ),
            ],
            const SizedBox(height: 16),
            const Text('마지막 갱신 시각'),
            Text(_observedAtLabel),
            const SizedBox(height: 16),
            if (widget.onSave != null && space.active)
              FilledButton(
                onPressed: widget.onSave,
                child: const Text('내 차 위치 저장'),
              ),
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
