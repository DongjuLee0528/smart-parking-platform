import 'package:flutter/material.dart';

import '../../../shared/api/api_error.dart';

import '../../floor_map/data/floor_map_api.dart';
import '../../floor_map/presentation/floor_map_page.dart';
import '../../nearby_parking_lots/domain/parking_lot_summary.dart';
import '../data/parking_lot_detail_api.dart';
import '../domain/parking_lot_detail.dart';
import 'widgets/parking_lot_availability_summary.dart';

class ParkingLotDetailPage extends StatelessWidget {
  const ParkingLotDetailPage({
    super.key,
    required this.summary,
    this.detail,
    this.loading = false,
    this.error,
    this.onRetry,
    this.floorMapApi,
  });

  final ParkingLotSummary summary;
  final ParkingLotDetail? detail;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final FloorMapApi? floorMapApi;

  @override
  Widget build(BuildContext context) {
    final data = detail;
    final distance = summary.distanceMeters;
    return Scaffold(
      appBar: AppBar(title: const Text('주차장 상세')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(data?.name ?? summary.name, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(data?.address ?? summary.address),
          Text(distance == null
              ? '거리 정보 미확인'
              : distance < 1000
                  ? '거리 ${distance.round()} m'
                  : '거리 ${(distance / 1000).toStringAsFixed(1)} km'),
          const SizedBox(height: 24),
          if (loading) const LinearProgressIndicator(),
          if (error != null) ...[
            Semantics(liveRegion: true, child: Text(error!)),
            if (onRetry != null)
              TextButton(onPressed: loading ? null : onRetry, child: const Text('다시 시도')),
          ],
          const Text('운영시간'),
          Text(data?.operatingHours.isNotEmpty == true ? data!.operatingHours : '정보 미확인'),
          const SizedBox(height: 16),
          const Text('주차요금'),
          Text(data?.feeInformation.isNotEmpty == true ? data!.feeInformation : '정보 미확인'),
          const SizedBox(height: 24),
          Text('전체 주차면', style: Theme.of(context).textTheme.titleLarge),
          ParkingLotAvailabilitySummary(availability: data?.availability),
          const SizedBox(height: 24),
          Text('층별 주차 현황', style: Theme.of(context).textTheme.titleLarge),
          if (data == null || data.floors.isEmpty)
            const Text('층별 정보 미확인')
          else
            for (final floor in data.floors)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(floor.name),
                subtitle: ParkingLotAvailabilitySummary(availability: floor.availability),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(builder: (_) => FloorMapPage(
                    parkingLotId: summary.id,
                    parkingLotName: data.name,
                    floorId: floor.id,
                    floorName: floor.name,
                    floors: data.floors,
                    api: floorMapApi,
                  )),
                ),
              ),
        ],
      ),
    );
  }
}

class ParkingLotDetailLoaderPage extends StatefulWidget {
  const ParkingLotDetailLoaderPage({super.key, required this.summary, this.api});

  final ParkingLotSummary summary;
  final ParkingLotDetailApi? api;

  @override
  State<ParkingLotDetailLoaderPage> createState() => _ParkingLotDetailLoaderPageState();
}

class _ParkingLotDetailLoaderPageState extends State<ParkingLotDetailLoaderPage> {
  late final _api = widget.api ?? DioParkingLotDetailApi();
  ParkingLotDetail? _detail;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _detail = null;
    });
    try {
      final detail = await _api.load(widget.summary.id);
      if (!mounted) return;
      setState(() => _detail = detail);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiError.message(
        error, '주차장 상세 정보를 확인하지 못했어요. 다시 시도해 주세요.',
      ));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ParkingLotDetailPage(
      summary: widget.summary,
      detail: _detail,
      loading: _loading,
      error: _error,
      onRetry: _load,
    );
  }
}
