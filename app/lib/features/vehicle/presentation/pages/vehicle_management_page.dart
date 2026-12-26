import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../shared/api/api_error.dart';

import '../../data/repositories/vehicle_repository_impl.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/repositories/vehicle_repository.dart';
import '../widgets/vehicle_list.dart';

class VehicleManagementPage extends StatefulWidget {
  const VehicleManagementPage({super.key, this.repository});

  final VehicleRepository? repository;

  @override
  State<VehicleManagementPage> createState() => _VehicleManagementPageState();
}

class _VehicleManagementPageState extends State<VehicleManagementPage> {
  final _formKey = GlobalKey<FormState>();
  final _plate = TextEditingController();
  final _nickname = TextEditingController();
  final _scrollController = ScrollController();
  late final _repository = widget.repository ?? VehicleRepositoryImpl();
  bool _isPrimary = false;
  bool _submitting = false;
  bool _confirmingDeletion = false;
  String? _error;
  Vehicle? _editing;
  bool _editRequiresReselection = false;
  String? _message;
  List<Vehicle> _vehicles = [];
  bool _loadingVehicles = false;
  bool _hasMore = false;
  int _page = 0;
  int _listRequestId = 0;
  String? _listError;

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  Future<void> _loadVehicles({bool append = false}) async {
    if (append && (_loadingVehicles || !_hasMore)) return;
    final requestId = ++_listRequestId;
    final page = append ? _page + 1 : 0;
    setState(() {
      _loadingVehicles = true;
      _listError = null;
      if (!append) {
        _vehicles = [];
        _hasMore = false;
      }
    });
    try {
      final result = await _repository.list(page: page);
      if (!mounted || requestId != _listRequestId) return;
      setState(() {
        _vehicles = append ? {
          for (final vehicle in [..._vehicles, ...result.items]) vehicle.id: vehicle,
        }.values.toList() : result.items;
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } catch (error) {
      if (mounted && requestId == _listRequestId) {
        setState(() => _listError = ApiError.message(error, '차량 목록을 불러오지 못했어요.'));
      }
    } finally {
      if (mounted && requestId == _listRequestId) {
        setState(() => _loadingVehicles = false);
      }
    }
  }

  void _startEdit(Vehicle vehicle) {
    if (_submitting) return;
    setState(() {
      _editing = vehicle;
      _editRequiresReselection = false;
      _plate.text = vehicle.plateNumber;
      _nickname.text = vehicle.nickname;
      _isPrimary = vehicle.isPrimary;
      _error = null;
      _message = null;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _clearForm() {
    _plate.clear();
    _nickname.clear();
    _editing = null;
    _editRequiresReselection = false;
    _isPrimary = false;
  }

  @override
  void dispose() {
    _plate.dispose();
    _nickname.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || _confirmingDeletion || _editRequiresReselection ||
        !_formKey.currentState!.validate()) {
      return;
    }
    final registration = VehicleRegistration(
      plateNumber: _plate.text,
      nickname: _nickname.text,
      isPrimary: _isPrimary,
    );
    final editing = _editing;
    setState(() {
      _submitting = true;
      _error = null;
      _message = null;
    });

    try {
      final vehicle = editing == null
          ? await _repository.register(registration)
          : await _repository.update(editing, registration);
      if (!mounted) return;
      setState(() {
        _clearForm();
        _message = editing == null
            ? '${vehicle.plateNumber} 차량을 등록했어요.'
            : '${vehicle.plateNumber} 차량을 수정했어요.';
      });
      await _loadVehicles();
    } on DioException catch (error) {
      if (!mounted) return;
      final conflict = _isVersionConflict(error);
      final missingVehicle = editing != null && error.response?.statusCode == 404;
      if (missingVehicle) {
        setState(() {
          _clearForm();
          _error = '이미 삭제됐거나 접근할 수 없는 차량입니다. 목록을 다시 확인해 주세요.';
        });
        await _loadVehicles();
        return;
      }
      final message = conflict
          ? '차량 정보가 변경됐어요. 최신 차량을 다시 선택해 주세요.'
          : switch (error.response?.statusCode) {
              409 => '이미 등록된 차량번호입니다.',
              422 => '차량번호와 별칭을 확인해 주세요.',
              401 => '로그인 정보를 다시 확인해 주세요.',
              403 => '접근 권한이 없어요.',
              _ => '차량 저장에 실패했어요. 연결을 확인하고 다시 시도해 주세요.',
            };
      setState(() {
        _error = message;
        if (conflict && editing != null) _editRequiresReselection = true;
      });
      if (conflict) await _loadVehicles();
    } catch (_) {
      if (mounted) {
        setState(() => _error = '차량 저장에 실패했어요. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  bool _isVersionConflict(DioException error) {
    final data = error.response?.data;
    return error.response?.statusCode == 409 &&
        data is Map<String, dynamic> && data['code'] == 'VERSION_CONFLICT';
  }

  Future<void> _deleteVehicle(Vehicle vehicle) async {
    if (_submitting || _confirmingDeletion) return;
    _confirmingDeletion = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('차량 삭제'),
          content: Text('${vehicle.plateNumber} 차량을 삭제할까요? 연결된 주차 위치가 해제될 수 있어요.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false),
              child: const Text('취소')),
            FilledButton(onPressed: () => Navigator.of(context).pop(true),
              child: const Text('삭제')),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      setState(() {
        _submitting = true;
        _error = null;
        _message = null;
      });
      await _repository.delete(vehicle);
      if (!mounted) return;
      setState(() {
        if (_editing?.id == vehicle.id) _clearForm();
        _message = '${vehicle.plateNumber} 차량을 삭제했어요.';
      });
      await _loadVehicles();
    } on DioException catch (error) {
      if (!mounted) return;
      final conflict = _isVersionConflict(error);
      final missingVehicle = error.response?.statusCode == 404;
      setState(() {
        if (_editing?.id == vehicle.id) {
          if (missingVehicle) _clearForm();
          if (conflict) _editRequiresReselection = true;
        }
        _error = conflict
            ? '차량 정보가 변경됐어요. 최신 차량을 다시 선택해 주세요.'
            : missingVehicle
                ? '이미 삭제됐거나 접근할 수 없는 차량입니다. 목록을 다시 확인해 주세요.'
                : ApiError.message(error, '차량 삭제에 실패했어요. 다시 시도해 주세요.');
      });
      if (conflict || missingVehicle) await _loadVehicles();
    } catch (_) {
      if (mounted) setState(() => _error = '차량 삭제에 실패했어요. 다시 시도해 주세요.');
    } finally {
      _confirmingDeletion = false;
      if (mounted && _submitting) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = _editing;
    return Scaffold(
      appBar: AppBar(title: const Text('내 차량')),
      body: Form(
        key: _formKey,
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.all(16),
          children: [
            Text(editing == null ? '차량 등록' : '차량 수정',
              style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('vehicle-plate'),
              controller: _plate,
              enabled: !_submitting,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: '차량번호',
                hintText: '예: 123가4567',
                border: OutlineInputBorder(),
              ),
              validator: (value) => VehicleRegistration.isValidPlate(value ?? '')
                  ? null : '올바른 차량번호를 입력해 주세요.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('vehicle-nickname'),
              controller: _nickname,
              enabled: !_submitting,
              maxLength: VehicleRegistration.maxNicknameLength,
              decoration: const InputDecoration(
                labelText: '별칭 (선택)',
                hintText: '예: 내 차',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  (value ?? '').trim().length > VehicleRegistration.maxNicknameLength
                      ? '별칭은 100자 이하로 입력해 주세요.' : null,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('대표 차량으로 등록'),
              value: _isPrimary,
              onChanged: _submitting ? null : (value) {
                setState(() => _isPrimary = value ?? false);
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submitting || _editRequiresReselection ? null : _submit,
              child: Text(editing == null ? '등록' : '수정'),
            ),
            if (editing != null)
              TextButton(
                onPressed: _submitting ? null : () => setState(() {
                  _clearForm();
                  _error = null;
                }),
                child: const Text('수정 취소'),
              ),
            if (_submitting) const LinearProgressIndicator(),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!)),
            if (_message != null)
              Semantics(liveRegion: true, child: Text(_message!)),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('등록된 차량', style: Theme.of(context).textTheme.titleLarge),
                TextButton(
                  onPressed: _submitting || _loadingVehicles ? null : () => _loadVehicles(),
                  child: const Text('새로고침'),
                ),
              ],
            ),
            if (_loadingVehicles) const LinearProgressIndicator(),
            if (_listError != null) ...[
              Semantics(liveRegion: true, child: Text(_listError!)),
              TextButton(
                onPressed: _submitting || _loadingVehicles ? null : () => _loadVehicles(),
                child: const Text('다시 시도'),
              ),
            ],
            if (!_loadingVehicles && _listError == null && _vehicles.isEmpty)
              const Text('등록된 차량이 없어요.'),
            VehicleList(
              vehicles: _vehicles,
              onEdit: _submitting ? null : _startEdit,
              onDelete: _submitting ? null : _deleteVehicle,
            ),
            if (_hasMore)
              TextButton(
                onPressed: _submitting || _loadingVehicles ? null : () => _loadVehicles(append: true),
                child: const Text('더 보기'),
              ),
          ],
        ),
      ),
    );
  }
}
