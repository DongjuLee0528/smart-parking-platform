import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../nearby_parking_lots/presentation/nearby_parking_lot_search_page.dart';
import '../../application/current_location_controller.dart';
import '../../application/location_permission_controller.dart';
import '../../domain/current_location.dart';

class LocationPermissionPrompt extends StatefulWidget {
  const LocationPermissionPrompt({
    super.key,
    this.controller = const LocationPermissionController(),
    this.currentLocation = const CurrentLocationController(),
    this.onLocationLoaded,
    this.onLocationInvalidated,
  });

  final LocationPermissionController controller;
  final CurrentLocationController currentLocation;
  final ValueChanged<CurrentLocation>? onLocationLoaded;
  final VoidCallback? onLocationInvalidated;

  @override
  State<LocationPermissionPrompt> createState() => _LocationPermissionPromptState();
}

class _LocationPermissionPromptState extends State<LocationPermissionPrompt>
    with WidgetsBindingObserver {
  bool _requesting = false;
  String? _feedback;
  bool _locating = false;
  bool _openingSettings = false;
  LocationPermission? _permission;
  CurrentLocation? _position;
  CurrentLocationFailure? _locationFailure;
  bool _needsLocationRefresh = false;
  int _locationRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkCachedPermission();
  }

  Future<void> _checkCachedPermission() async {
    if (_position == null && !_locating) return;
    _invalidateLocation(false);
    final revision = _locationRevision;
    bool permitted;
    try {
      permitted = await widget.currentLocation.hasPermission();
    } catch (_) {
      permitted = false;
    }
    if (mounted && revision == _locationRevision && !_requesting && !permitted) {
      _invalidateLocation(true);
    }
  }

  void _invalidateLocation(bool permissionDenied) {
    if (!mounted) return;
    if (!permissionDenied && _position == null &&
        _locationFailure == CurrentLocationFailure.permissionDenied) {
      return;
    }
    _locationRevision++;
    setState(() {
      _position = null;
      _locating = false;
      _permission = null;
      _needsLocationRefresh = true;
      _feedback = permissionDenied ? null : '현재 위치를 다시 확인해 주세요.';
      _locationFailure = permissionDenied ? CurrentLocationFailure.permissionDenied : null;
    });
    widget.onLocationInvalidated?.call();
  }

  Future<void> _request() async {
    if (_requesting || _locating || _openingSettings) return;
    setState(() {
      _requesting = true;
      _needsLocationRefresh = false;
      _feedback = null;
      _permission = null;
      _position = null;
      _locationFailure = null;
    });
    widget.onLocationInvalidated?.call();

    String feedback;
    var granted = false;
    LocationPermission? permission;
    try {
      permission = await widget.controller.request();
      granted = permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
      feedback = switch (permission) {
        LocationPermission.whileInUse || LocationPermission.always =>
          '위치 접근이 허용되었어요.',
        LocationPermission.denied => '위치 접근이 허용되지 않았어요.',
        LocationPermission.deniedForever =>
          '위치 권한이 영구적으로 거부되었어요. 앱 설정에서 허용할 수 있어요.',
        _ => '위치 권한을 확인하지 못했어요.',
      };
    } catch (_) {
      feedback = '위치 권한을 요청하지 못했어요. 다시 시도해 주세요.';
    }

    if (!mounted) return;
    setState(() {
      _requesting = false;
      _feedback = feedback;
      _permission = permission;
    });
    if (granted) await _loadLocation();
  }

  Future<void> _openSettings() async {
    if (_openingSettings || _requesting || _locating) return;
    setState(() => _openingSettings = true);
    bool opened;
    try {
      opened = await widget.controller.openSettings();
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    setState(() {
      _openingSettings = false;
      if (!opened) {
        _feedback = '앱 설정을 열지 못했어요. 기기 설정에서 위치 권한을 확인해 주세요.';
      } else {
        _feedback = '앱 설정에서 위치 권한을 허용한 뒤 다시 확인해 주세요.';
      }
    });
  }

  void _openSearch() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NearbyParkingLotSearchPage(
          location: _position,
          currentLocation: widget.currentLocation,
          onLocationInvalidated: _invalidateLocation,
        ),
      ),
    );
  }

  Future<void> _loadLocation() async {
    if (_locating || _requesting || _openingSettings) return;
    final revision = ++_locationRevision;
    setState(() {
      _locating = true;
      _needsLocationRefresh = false;
      _locationFailure = null;
    });
    widget.onLocationInvalidated?.call();

    CurrentLocation? position;
    CurrentLocationFailure? failure;
    try {
      position = await widget.currentLocation.load();
    } on CurrentLocationFailure catch (error) {
      failure = error;
    }
    if (!mounted || revision != _locationRevision) return;
    setState(() {
      _locating = false;
      _position = position;
      _locationFailure = failure;
    });
    if (position != null) widget.onLocationLoaded?.call(position);
  }

  String _locationMessage(CurrentLocationFailure failure) => switch (failure) {
    CurrentLocationFailure.permissionDenied => '현재 위치를 확인하려면 위치 권한을 허용해 주세요.',
    CurrentLocationFailure.serviceDisabled => '기기의 위치 서비스를 켜 주세요.',
    CurrentLocationFailure.timeout => '현재 위치를 확인하는 데 시간이 너무 오래 걸렸어요.',
    CurrentLocationFailure.deviceError => '현재 위치를 확인하지 못했어요.',
  };

  @override
  Widget build(BuildContext context) {
    final denied = _permission == LocationPermission.denied ||
        _permission == LocationPermission.deniedForever ||
        _locationFailure == CurrentLocationFailure.permissionDenied;
    final busy = _requesting || _locating || _openingSettings;
    return ExpansionTile(
      title: const Text('위치로 주변 주차장 찾기'),
      childrenPadding: const EdgeInsets.all(16),
      children: [
        const Text('현재 위치는 가까운 주차장을 찾는 데 사용해요.'),
        TextButton(
          onPressed: busy ? null : _request,
          child: Text(switch (_permission) {
            LocationPermission.denied => '위치 권한 다시 요청',
            LocationPermission.deniedForever => '위치 권한 다시 확인',
            _ => '위치 권한 요청',
          }),
        ),
        if (_feedback != null)
          Semantics(liveRegion: true, child: Text(_feedback!)),
        if (denied || _needsLocationRefresh) ...[
          if (_permission == LocationPermission.deniedForever)
            TextButton(
              onPressed: busy ? null : _openSettings,
              child: const Text('앱 설정 열기'),
            ),
          TextButton(
            onPressed: busy ? null : _openSearch,
            child: const Text('주차장명·주소로 찾기'),
          ),
        ],
        if (_needsLocationRefresh && !denied)
          TextButton(
            onPressed: busy ? null : _loadLocation,
            child: const Text('현재 위치 다시 조회'),
          ),
        if (_locating) const LinearProgressIndicator(),
        if (_position != null) ...[
          if (!_locating)
            Semantics(liveRegion: true, child: const Text('현재 위치를 확인했어요.')),
          TextButton(
            onPressed: busy ? null : _loadLocation,
            child: const Text('현재 위치 다시 조회'),
          ),
          TextButton(
            onPressed: busy ? null : _openSearch,
            child: const Text('주변 주차장 찾기'),
          ),
        ],
        if (_locationFailure case final failure?) ...[
          Semantics(liveRegion: true, child: Text(_locationMessage(failure))),
          if (failure != CurrentLocationFailure.permissionDenied)
            TextButton(
              onPressed: _loadLocation,
              child: const Text('위치 조회 다시 시도'),
            ),
        ],
      ],
    );
  }
}
