import 'package:flutter/material.dart';

import '../../../shared/api/api_error.dart';

import '../../location/application/current_location_controller.dart';
import '../../location/domain/current_location.dart';
import '../application/nearby_parking_lot_search_controller.dart';
import '../domain/parking_lot_summary.dart';
import 'widgets/nearby_parking_lot_list.dart';

class NearbyParkingLotSearchPage extends StatefulWidget {
  const NearbyParkingLotSearchPage({
    super.key,
    this.location,
    this.controller,
    this.currentLocation = const CurrentLocationController(),
    this.onLocationInvalidated,
  });

  final CurrentLocation? location;
  final NearbyParkingLotSearchController? controller;
  final CurrentLocationController currentLocation;
  final ValueChanged<bool>? onLocationInvalidated;

  @override
  State<NearbyParkingLotSearchPage> createState() => _NearbyParkingLotSearchPageState();
}

class _NearbyParkingLotSearchPageState extends State<NearbyParkingLotSearchPage>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  late final _controller = widget.controller ?? NearbyParkingLotSearchController();
  late CurrentLocation? _position = widget.location;
  List<ParkingLotSummary> _items = [];
  String _keyword = '';
  String? _error;
  bool _busy = false;
  bool _searched = false;
  bool _hasMore = false;
  int _page = 0;
  int _locationRevision = 0;
  bool _refreshingLocation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_position != null) _search();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkCachedPermission();
  }

  Future<bool> _hasPermission() async {
    try {
      return await widget.currentLocation.hasPermission();
    } catch (_) {
      return false;
    }
  }

  void _invalidateLocation({bool permissionDenied = true, bool notify = true}) {
    _locationRevision++;
    setState(() {
      _position = null;
      _items = [];
      _hasMore = false;
      _searched = false;
      _page = 0;
    });
    if (notify) widget.onLocationInvalidated?.call(permissionDenied);
  }

  Future<void> _checkCachedPermission() async {
    if (_position == null && !_refreshingLocation) return;
    _invalidateLocation(notify: false);
    final revision = _locationRevision;
    final permitted = await _hasPermission();
    if (!mounted || revision != _locationRevision) return;
    widget.onLocationInvalidated?.call(!permitted);
    if (!permitted && !_busy) {
      setState(() => _error = '위치 권한을 확인하거나 주차장명·주소로 검색해 주세요.');
    }
  }

  Future<void> _search({bool append = false, bool refresh = false}) async {
    if (_busy) return;
    final query = append || refresh ? _keyword : _input.text.trim();
    if (!append && !refresh) _keyword = query;
    if (query.isEmpty && _position == null && !refresh) return;

    setState(() {
      _busy = true;
      _error = null;
      if (!append) {
        _items = [];
        _hasMore = false;
        _searched = false;
      }
    });

    try {
      if (refresh) {
        final revision = _locationRevision;
        _refreshingLocation = true;
        try {
          final position = await widget.currentLocation.load();
          if (!mounted || revision != _locationRevision) return;
          _position = position;
        } on CurrentLocationFailure catch (failure) {
          if (!mounted || revision != _locationRevision) return;
          if (failure == CurrentLocationFailure.permissionDenied) {
            _invalidateLocation();
          }
          setState(() {
            _position = null;
            _error = switch (failure) {
              CurrentLocationFailure.permissionDenied => '위치 권한을 확인하거나 주차장명·주소로 검색해 주세요.',
              CurrentLocationFailure.serviceDisabled => '기기의 위치 서비스를 켜 주세요. 주차장명·주소 검색도 가능해요.',
              CurrentLocationFailure.timeout => '위치 조회 시간이 초과되었어요. 다시 시도해 주세요.',
              CurrentLocationFailure.deviceError => '현재 위치를 확인하지 못했어요.',
            };
          });
          return;
        } finally {
          _refreshingLocation = false;
        }
      }

      if (!mounted) return;
      var appendResults = append;
      if (_position != null) {
        final permitted = await _hasPermission();
        if (!mounted) return;
        if (!permitted || _position == null) {
          _invalidateLocation(permissionDenied: !permitted);
          appendResults = false;
          if (query.isEmpty) {
            setState(() => _error = permitted
                ? '현재 위치를 다시 조회하거나 주차장명·주소로 검색해 주세요.'
                : '위치 권한을 확인하거나 주차장명·주소로 검색해 주세요.');
            return;
          }
        }
      }
      final position = _position;
      final result = await _controller.search(
        keyword: query,
        location: position,
        page: appendResults ? _page + 1 : 0,
      );
      if (!mounted || !identical(position, _position)) return;
      setState(() {
        _keyword = query;
        _page = result.page;
        _hasMore = result.hasMore;
        _searched = true;
        _items = appendResults ? [..._items, ...result.items] : result.items;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = ApiError.message(
          error, '주차장 검색에 실패했어요. 연결을 확인하고 다시 시도해 주세요.',
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('주차장 찾기')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _input,
              enabled: !_busy,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                labelText: '주차장명 또는 주소',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : () => _search(),
              child: const Text('검색'),
            ),
            if (widget.location != null)
              TextButton(
                onPressed: _busy ? null : () => _search(refresh: true),
                child: const Text('현재 위치 및 검색 결과 새로고침'),
              ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!)),
            if (_searched && _items.isEmpty && _error == null)
              const Text('검색 결과가 없어요.'),
            if (!_searched && !_busy && _error == null)
              const Text('주차장명 또는 주소를 입력해 주세요.'),
            if (_items.isNotEmpty)
              Expanded(child: NearbyParkingLotList(items: _items)),
            if (_hasMore)
              TextButton(
                onPressed: _busy ? null : () => _search(append: true),
                child: const Text('더 보기'),
              ),
          ],
        ),
      ),
    );
  }
}
