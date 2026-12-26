import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../shared/api/api_error.dart';

import '../../vehicle/data/repositories/vehicle_repository_impl.dart';
import '../../vehicle/domain/entities/vehicle.dart';
import '../../vehicle/domain/repositories/vehicle_repository.dart';
import '../data/saved_parking_location_api.dart';
import '../domain/saved_parking_location.dart';

class SavedParkingLocationPage extends StatefulWidget {
  const SavedParkingLocationPage({
    super.key,
    required this.parkingLotId,
    this.parkingLotName,
    required this.floorId,
    required this.floorName,
    required this.zoneId,
    required this.zoneName,
    required this.parkingSpaceId,
    required this.spaceNumber,
    this.api,
    this.vehicleRepository,
  });

  final String parkingLotId;
  final String? parkingLotName;
  final String floorId;
  final String floorName;
  final String zoneId;
  final String zoneName;
  final String parkingSpaceId;
  final String spaceNumber;
  final SavedParkingLocationApi? api;
  final VehicleRepository? vehicleRepository;

  @override
  State<SavedParkingLocationPage> createState() => _SavedParkingLocationPageState();
}

class _SavedParkingLocationPageState extends State<SavedParkingLocationPage> {
  late final SavedParkingLocationApi _api;
  late final _vehicles = widget.vehicleRepository ?? VehicleRepositoryImpl();

  final _items = <Vehicle>[];
  Vehicle? _selected;
  int _page = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool _saving = false;
  String? _loadError;
  String? _saveError;
  SavedParkingLocation? _saved;

  String get _locationLabel =>
      '${widget.parkingLotName ?? '선택한 주차장'} ${widget.floorName} ${widget.zoneName} ${widget.spaceNumber}';

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? DioSavedParkingLocationApi();
    _loadVehicles();
  }

  Future<void> _loadVehicles({bool append = false}) async {
    if (_loading || _saving || (append && !_hasMore)) return;
    setState(() {
      _loading = true;
      _loadError = null;
      if (!append) {
        _items.clear();
        _selected = null;
        _hasMore = false;
      }
    });
    try {
      final result = await _vehicles.list(page: append ? _page + 1 : 0);
      if (!mounted) return;
      setState(() {
        final ids = _items.map((vehicle) => vehicle.id).toSet();
        _items.addAll(result.items.where((vehicle) => ids.add(vehicle.id)));
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = ApiError.message(error, '차량 목록을 불러오지 못했어요.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('확인'),
            ),
          ],
        ),
      ) ?? false;

  String? _confirmationMessage(DioException error) {
    final body = error.response?.data;
    if (error.response?.statusCode != 409 || body is! Map) return null;
    return switch (body['code']) {
      'EMPTY_SPACE_CONFIRM_REQUIRED' =>
        '서버에서 빈 주차면으로 확인했어요. 실제 주차한 면이 맞는지 확인해 주세요. 확인하면 현재 저장된 주차 위치가 있을 경우 새 위치로 변경돼요.',
      'DUPLICATE_SELECTION_CONFIRM_REQUIRED' =>
        '기존에 저장한 주차 위치가 있어요. 확인하면 기존 위치가 새 위치로 변경되며, 빈 주차면으로 판단되어도 저장돼요. 실제 차량과 주차면을 다시 확인해 주세요.',
      _ => null,
    };
  }

  Future<void> _save() async {
    final vehicle = _selected;
    if (_saving || _loading || _saved != null || vehicle == null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final accepted = await _confirm(
        '주차 위치 저장 확인',
        '${vehicle.plateNumber} 차량을 $_locationLabel에 저장할까요? 실제 주차 위치를 확인해 주세요.',
      );
      if (!mounted || !accepted) return;
      SavedParkingLocation location;
      try {
        location = await _api.save(
          vehicleId: vehicle.id, parkingSpaceId: widget.parkingSpaceId, confirm: false,
        );
      } on DioException catch (error) {
        final message = _confirmationMessage(error);
        if (message == null) rethrow;
        if (!mounted || !(await _confirm('주차 위치 재확인', '$message\n\n${vehicle.plateNumber} · $_locationLabel'))) return;
        if (!mounted) return;
        location = await _api.save(
          vehicleId: vehicle.id, parkingSpaceId: widget.parkingSpaceId, confirm: true,
        );
      }
      if (!mounted) return;
      final snapshot = location.snapshot;
      if (snapshot.parkingLotId != widget.parkingLotId ||
          snapshot.floorId != widget.floorId || snapshot.zoneId != widget.zoneId ||
          snapshot.spaceNumber != widget.spaceNumber) {
        throw const FormatException('Saved parking location differs from selection');
      }
      setState(() => _saved = location);
    } catch (error) {
      if (mounted) {
        setState(() => _saveError = ApiError.message(
          error, '저장 결과를 확인하지 못했어요. 위치와 차량을 다시 확인해 주세요.',
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('내 차 위치 저장')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (saved != null) ...[
              const Text('주차 위치를 저장했어요.'),
              Text(saved.snapshot.parkingLotName),
              Text('${saved.snapshot.floorName} ${saved.snapshot.zoneName} ${saved.snapshot.spaceNumber}'),
              Text(saved.snapshot.plateNumber ?? _selected!.plateNumber),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('완료')),
            ] else ...[
              Text(_locationLabel,
                style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              const Text('저장할 차량을 선택해 주세요.'),
              if (_loading) const LinearProgressIndicator(),
              if (_loadError != null) ...[
                Text(_loadError!),
                TextButton(
                  onPressed: _loading || _saving ? null : () => _loadVehicles(append: _items.isNotEmpty),
                  child: const Text('다시 시도'),
                ),
              ],
              if (_items.isEmpty && !_loading && _loadError == null)
                const Text('등록된 차량이 없어요. 차량을 먼저 등록해 주세요.'),
              if (_items.isNotEmpty)
                DropdownButton<Vehicle>(
                  value: _selected,
                  hint: const Text('차량 선택'),
                  isExpanded: true,
                  items: [
                    for (final vehicle in _items)
                      DropdownMenuItem(
                        value: vehicle,
                        child: Text(vehicle.plateNumber, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: _saving || _loading ? null : (vehicle) {
                    setState(() {
                      _selected = vehicle;
                      _saveError = null;
                    });
                  },
                ),
              if (_hasMore && _loadError == null)
                TextButton(
                  onPressed: _loading || _saving ? null : () => _loadVehicles(append: true),
                  child: const Text('차량 더 보기'),
                ),
              const SizedBox(height: 16),
              const Text('자동 판단 정보와 실제 주차 위치가 다를 수 있어요. 직접 확인한 후 저장해 주세요.'),
              if (_saveError != null) Semantics(liveRegion: true, child: Text(_saveError!)),
              if (_saving) const LinearProgressIndicator(),
              FilledButton(
                onPressed: _selected == null || _saving || _loading ? null : _save,
                child: const Text('위치 저장'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
