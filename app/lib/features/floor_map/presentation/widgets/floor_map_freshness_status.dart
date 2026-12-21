import 'package:flutter/material.dart';

String formatFloorMapTime(DateTime? value) {
  final time = value?.toLocal();
  if (time == null) return '갱신 시각 미확인';
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${time.year}-${twoDigits(time.month)}-${twoDigits(time.day)} '
      '${twoDigits(time.hour)}:${twoDigits(time.minute)}:${twoDigits(time.second)}';
}

class FloorMapFreshnessStatus extends StatelessWidget {
  const FloorMapFreshnessStatus({
    super.key,
    required this.loading,
    required this.failed,
    required this.hasSnapshot,
    required this.lastFetchedAt,
    required this.lastObservedAt,
    required this.staleCount,
    required this.missingCount,
  });

  final bool loading;
  final bool failed;
  final bool hasSnapshot;
  final DateTime? lastFetchedAt;
  final DateTime? lastObservedAt;
  final int staleCount;
  final int missingCount;

  @override
  Widget build(BuildContext context) {
    final requestState = loading ? '조회 중' : failed ? '조회 실패'
        : hasSnapshot ? '조회 성공' : '미조회';
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('서버 상태: $requestState'),
          const Text('실시간 연결: 미연동'),
          Text('마지막 서버 조회: ${formatFloorMapTime(lastFetchedAt)}'),
          Text('마지막 관측 시각: ${formatFloorMapTime(lastObservedAt)}'),
          if (staleCount > 0) Text('오래된 주차면 정보 $staleCount개'),
          if (missingCount > 0) Text('갱신 시각 미확인 주차면 $missingCount개'),
          if (hasSnapshot && (failed || loading))
            const Text('이전 조회 결과를 표시하고 있어요.'),
        ],
      ),
    );
  }
}
