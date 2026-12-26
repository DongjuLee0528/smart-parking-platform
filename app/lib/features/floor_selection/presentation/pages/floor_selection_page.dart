import 'dart:async';

import 'package:flutter/material.dart';

import '../../../floor_map/domain/floor_map_snapshot.dart';
import '../../../floor_map/presentation/widgets/parking_space_marker.dart';
import '../../../floor_map/presentation/widgets/parking_space_detail_sheet.dart';
import '../../../floor_map/presentation/widgets/floor_map_freshness_status.dart';
import '../../../occupancy/domain/occupancy_state.dart';
import '../../../occupancy/presentation/widgets/occupancy_state_badge.dart';
import '../../../../shared/api/api_error.dart';
import '../../../parking_lot_details/domain/parking_lot_detail.dart';
import '../../../saved_parking_location/data/saved_parking_location_api.dart';
import '../../../saved_parking_location/presentation/saved_parking_location_page.dart';
import '../../../vehicle/domain/repositories/vehicle_repository.dart';
import '../../application/floor_selection_controller.dart';

class FloorSelectionPage extends StatefulWidget {
  const FloorSelectionPage({
    super.key,
    required this.parkingLotId,
    this.parkingLotName,
    required this.floors,
    required this.initialFloorId,
    this.controller,
    this.now,
    this.savedLocationApi,
    this.vehicleRepository,
  });

  final String parkingLotId;
  final String? parkingLotName;
  final List<ParkingLotFloor> floors;
  final String initialFloorId;
  final FloorSelectionController? controller;
  final DateTime Function()? now;
  final SavedParkingLocationApi? savedLocationApi;
  final VehicleRepository? vehicleRepository;

  @override
  State<FloorSelectionPage> createState() => _FloorSelectionPageState();
}

class _FloorSelectionPageState extends State<FloorSelectionPage> {
  late final _controller = widget.controller ?? FloorSelectionController();
  late final _floors = [...widget.floors]
    ..sort((first, second) => first.floorOrder.compareTo(second.floorOrder));
  late String _floorId;
  String _zoneId = '';
  List<FloorMapZone> _zones = [];
  FloorSelectionResult? _result;
  bool _loading = false;
  String? _error;
  int _requestId = 0;
  DateTime? _lastFetchedAt;
  Timer? _freshnessTimer;
  bool _openingSave = false;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void dispose() {
    _freshnessTimer?.cancel();
    super.dispose();
  }

  void _scheduleFreshnessCheck() {
    _freshnessTimer?.cancel();
    final now = _now;
    DateTime? next;
    for (final space in _result?.snapshot.spaces ?? const <FloorMapSpace>[]) {
      final boundary = space.observedAt?.add(floorObservationMaxAge);
      if (space.active && boundary != null && boundary.isAfter(now) &&
          (next == null || boundary.isBefore(next))) {
        next = boundary;
      }
    }
    if (next != null) {
      _freshnessTimer = Timer(next.difference(now), () {
        if (!mounted) return;
        setState(() {});
        _scheduleFreshnessCheck();
      });
    }
  }

  bool _isUnconfirmed(FloorMapSpace space, DateTime now) =>
      _loading || _error != null || space.observedAt == null || space.isObservationStaleAt(now);

  @override
  void initState() {
    super.initState();
    if (_floors.isNotEmpty) {
      _floorId = _floors.any((floor) => floor.id == widget.initialFloorId)
          ? widget.initialFloorId : _floors.first.id;
      _load();
    }
  }

  Future<void> _load({bool preserveResult = false}) async {
    if (_loading && preserveResult) return;
    final requestId = ++_requestId;
    final floorId = _floorId;
    setState(() {
      _loading = true;
      _error = null;
      if (!preserveResult) {
        _result = null;
        _lastFetchedAt = null;
        _freshnessTimer?.cancel();
      }
    });
    try {
      final result = await _controller.load(widget.parkingLotId, floorId);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _zones = result.snapshot.zones;
        if (!_zones.any((zone) => zone.id == _zoneId)) _zoneId = '';
        _result = result;
        _lastFetchedAt = _now;
        _loading = false;
      });
      _scheduleFreshnessCheck();
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = ApiError.message(error, '도면 및 주차면 정보를 가져오지 못했어요.');
        _loading = false;
      });
    }
  }

  void _selectFloor(String? floorId) {
    if (floorId == null || floorId == _floorId) return;
    setState(() {
      _floorId = floorId;
      _zoneId = '';
      _zones = [];
    });
    _load();
  }

  void _selectZone(String? zoneId) {
    if (zoneId == null || zoneId == _zoneId) return;
    setState(() => _zoneId = zoneId);
    _load();
  }

  void _showSpaceDetails(FloorMapSpace space) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ParkingSpaceDetailSheet(
        space: space,
        unconfirmed: _isUnconfirmed(space, _now),
        onSave: () => _openSave(space),
        now: () => _now,
      ),
    );
  }

  Future<void> _openSave(FloorMapSpace space) async {
    if (_openingSave) return;
    _openingSave = true;
    final floor = _floors.firstWhere((item) => item.id == _floorId);
    final zoneName = _zones.where((zone) => zone.id == space.zoneId)
        .firstOrNull?.name ?? '구역 미확인';
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => SavedParkingLocationPage(
          parkingLotId: widget.parkingLotId,
          parkingLotName: widget.parkingLotName,
          floorId: floor.id,
          floorName: floor.name,
          zoneId: space.zoneId,
          zoneName: zoneName,
          parkingSpaceId: space.id,
          spaceNumber: space.number,
          api: widget.savedLocationApi,
          vehicleRepository: widget.vehicleRepository,
        ),
      ));
    } finally {
      _openingSave = false;
    }
  }

  Widget _drawing(FloorSelectionResult result, List<FloorMapSpace> spaces,
      Set<String> unconfirmedSpaceIds) {
    final drawing = result.snapshot.drawing;
    final bytes = result.drawingBytes;
    if (drawing == null || bytes == null || drawing.width <= 0 || drawing.height <= 0) {
      return const Text('도면 정보 미확인');
    }
    if (drawing.mediaType != 'image/png' && drawing.mediaType != 'image/jpeg') {
      return const Text('이 도면 형식은 현재 미리보기를 지원하지 않아요.');
    }
    return AspectRatio(
      aspectRatio: drawing.width / drawing.height,
      child: Image.memory(
        bytes,
        fit: BoxFit.fill,
        frameBuilder: (context, image, frame, wasSynchronouslyLoaded) {
          if (frame == null && !wasSynchronouslyLoaded) {
            return const Center(child: Text('도면을 불러오는 중이에요.'));
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              image,
              ParkingSpaceOverlay(
                spaces: spaces,
                onSpaceSelected: _showSpaceDetails,
                unconfirmedSpaceIds: unconfirmedSpaceIds,
              ),
            ],
          );
        },
        errorBuilder: (_, _, _) => const Center(child: Text('도면을 표시하지 못했어요.')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_floors.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('주차면 도면')),
        body: const Center(child: Text('선택할 층이 없어요.')),
      );
    }

    final floor = _floors.firstWhere((item) => item.id == _floorId);
    final result = _result;
    final spaces = result?.snapshot.spaces.where(
      (space) => space.active && (_zoneId.isEmpty || space.zoneId == _zoneId),
    ).toList() ?? const <FloorMapSpace>[];
    final now = _now;
    final unconfirmedSpaceIds = {
      for (final space in spaces)
        if (_isUnconfirmed(space, now)) space.id,
    };
    DateTime? lastObservedAt;
    for (final space in spaces) {
      final observedAt = space.observedAt;
      if (observedAt != null &&
          (lastObservedAt == null || observedAt.isAfter(lastObservedAt))) {
        lastObservedAt = observedAt;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text('${floor.name} 주차면 도면')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButton<String>(
            key: const ValueKey('floor-selection'),
            value: _floorId,
            isExpanded: true,
            items: [
              for (final option in _floors)
                DropdownMenuItem(value: option.id, child: Text(option.name)),
            ],
            onChanged: _selectFloor,
          ),
          DropdownButton<String>(
            key: const ValueKey('zone-selection'),
            value: _zoneId,
            isExpanded: true,
            items: [
              const DropdownMenuItem(value: '', child: Text('전체 구역')),
              for (final zone in _zones)
                DropdownMenuItem(value: zone.id, child: Text(zone.name)),
            ],
            onChanged: _zones.isEmpty ? null : _selectZone,
          ),
          const SizedBox(height: 8),
          const OccupancyStateLegend(),
          const SizedBox(height: 16),
          FloorMapFreshnessStatus(
            loading: _loading,
            failed: _error != null,
            hasSnapshot: result != null,
            lastFetchedAt: _lastFetchedAt,
            lastObservedAt: lastObservedAt,
            staleCount: spaces.where((space) => space.isObservationStaleAt(now)).length,
            missingCount: spaces.where((space) => space.observedAt == null).length,
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) ...[
            Semantics(liveRegion: true, child: Text(_error!)),
            TextButton(
              onPressed: () => _load(preserveResult: result != null),
              child: const Text('다시 시도'),
            ),
          ],
          if (result != null) ...[
            TextButton(
              onPressed: _loading ? null : () => _load(preserveResult: true),
              child: const Text('주차면 상태 새로고침'),
            ),
            _drawing(result, spaces, unconfirmedSpaceIds),
            const SizedBox(height: 16),
            Text('조회된 주차면 ${spaces.length}개'),
            if (spaces.isEmpty) const Text('이 구역에 표시할 주차면이 없어요.'),
            for (final space in spaces)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(space.number),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OccupancyStateBadge(state: unconfirmedSpaceIds.contains(space.id)
                        ? OccupancyState.unknown : space.state),
                    if (unconfirmedSpaceIds.contains(space.id))
                      const Text('마지막 관측 정보 · 현재 상태 미확인'),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showSpaceDetails(space),
              ),
          ],
        ],
      ),
    );
  }
}
