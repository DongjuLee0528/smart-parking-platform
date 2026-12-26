import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/firebase/firebase_auth_boundary.dart';
import '../../location/domain/current_location.dart';
import '../../location/presentation/widgets/location_permission_prompt.dart';
import '../../nearby_parking_lots/data/nearby_parking_lot_api.dart';
import '../../nearby_parking_lots/domain/parking_lot_summary.dart';
import '../../nearby_parking_lots/presentation/nearby_parking_lot_search_page.dart';
import '../../nearby_parking_lots/presentation/widgets/nearby_parking_lot_list.dart';
import '../../saved_parking_location/data/models/saved_parking_location_model.dart';
import '../../saved_parking_location/domain/saved_parking_location.dart';
import '../../vehicle/presentation/pages/vehicle_management_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.auth, this.loadActiveLocation});

  final FirebaseAuthBoundary auth;
  final Future<SavedParkingLocation?> Function()? loadActiveLocation;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<SavedParkingLocation?> _activeLocation = _loadActiveLocation();
  List<ParkingLotSummary> _nearby = [];
  bool _loadingNearby = false;
  bool _searchedNearby = false;
  String? _nearbyError;
  int _nearbyRevision = 0;

  void _clearNearby() {
    _nearbyRevision++;
    setState(() {
      _nearby = [];
      _loadingNearby = false;
      _searchedNearby = false;
      _nearbyError = null;
    });
  }

  Future<void> _loadNearby(CurrentLocation location) async {
    final revision = ++_nearbyRevision;
    setState(() {
      _nearby = [];
      _loadingNearby = true;
      _searchedNearby = false;
      _nearbyError = null;
    });
    final client = createApiClient(widget.auth);
    try {
      final result = await DioNearbyParkingLotApi(client: client)
          .nearby(location, page: 0);
      if (!mounted || revision != _nearbyRevision) return;
      setState(() {
        _nearby = result.items;
        _searchedNearby = true;
      });
    } catch (error) {
      if (mounted && revision == _nearbyRevision) {
        setState(() => _nearbyError = ApiError.message(
          error, '주변 주차장을 불러오지 못했어요. 다시 시도해 주세요.',
        ));
      }
    } finally {
      client.close();
      if (mounted && revision == _nearbyRevision) {
        setState(() => _loadingNearby = false);
      }
    }
  }

  Future<SavedParkingLocation?> _loadActiveLocation() async {
    if (widget.loadActiveLocation case final loader?) return loader();
    final client = createApiClient(widget.auth);
    try {
      final response = await client.get<Map<String, dynamic>>(
        '/saved-parking-locations/active',
      );
      final data = response.data?['data'];
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid saved parking location response');
      }
      return SavedParkingLocationModel.fromJson(data);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() => _activeLocation = _loadActiveLocation());
  }

  Future<void> _signOut() async {
    try {
      await widget.auth.signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('로그아웃하지 못했습니다. 다시 시도해 주세요.')),
        );
      }
    }
  }

  void _showProfile() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('마이', style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 16),
              const Text('Smart Parking 계정'),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _signOut();
                },
                child: const Text('로그아웃'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF3182F6);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? const Color(0xFFAAB5C7) : const Color(0xFF6B7280);
    final background = dark ? const Color(0xFF111827) : const Color(0xFFF7F9FC);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        title: const Text(
          'Smart Parking',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [TextButton(onPressed: _signOut, child: const Text('로그아웃'))],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              const Text(
                '안녕하세요, 운전자님',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              FutureBuilder<SavedParkingLocation?>(
                future: _activeLocation,
                builder: (context, snapshot) {
                  final location = snapshot.data;
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: LinearProgressIndicator(),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ApiError.message(snapshot.error!, '내 주차 위치를 확인하지 못했어요.')),
                            TextButton(
                              onPressed: () => setState(
                                () => _activeLocation = _loadActiveLocation(),
                              ),
                              child: const Text('다시 시도'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (location == null) {
                    return Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: blue,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '내 주차 위치',
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            '아직 저장된 위치가 없어요',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '주차 후 위치를 기록해 보세요',
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 28),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () =>
                                  _open(const NearbyParkingLotSearchPage()),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: blue,
                              ),
                              child: const Text('주차장 찾기'),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '주차 위치 저장됨',
                            style: TextStyle(
                              color: blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '내 차는 여기 있어요',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            location.snapshot.parkingLotName,
                            style: TextStyle(color: muted),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '${location.snapshot.floorName} · ${location.snapshot.zoneName} · ${location.snapshot.spaceNumber}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '내 주변 주차장',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),
                  TextButton(
                    onPressed: () => _open(const NearbyParkingLotSearchPage()),
                    child: const Text('전체 보기'),
                  ),
                ],
              ),
              Text('가까운 곳부터 보여드려요', style: TextStyle(color: muted)),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.search, color: blue),
                  title: const Text('지역·주차장 검색'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(const NearbyParkingLotSearchPage()),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: LocationPermissionPrompt(
                  onLocationLoaded: _loadNearby,
                  onLocationInvalidated: _clearNearby,
                ),
              ),
              const SizedBox(height: 10),
              if (_loadingNearby) const LinearProgressIndicator(),
              if (_nearby.isNotEmpty)
                SizedBox(
                  height: _nearby.length.clamp(0, 3) * 96.0,
                  child: NearbyParkingLotList(items: _nearby.take(3).toList()),
                ),
              if (_nearbyError != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(_nearbyError!),
                  ),
                ),
              if (_searchedNearby && _nearby.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text('이 위치에서 찾은 주차장이 없어요.'),
                  ),
                ),
              if (!_loadingNearby && !_searchedNearby && _nearbyError == null)
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(
                      '주변 주차장을 보려면 위치를 확인하거나 주차장명으로 검색해 주세요.',
                      style: TextStyle(color: muted),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          if (index == 1) _open(const NearbyParkingLotSearchPage());
          if (index == 2) _open(const VehicleManagementPage());
          if (index == 3) _showProfile();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '홈',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_parking_outlined),
            label: '주차장',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            label: '내 차량',
          ),
          NavigationDestination(icon: Icon(Icons.person_outline), label: '마이'),
        ],
      ),
    );
  }
}
