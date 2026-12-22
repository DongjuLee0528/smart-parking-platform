import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/vehicle_repository_impl.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/repositories/vehicle_repository.dart';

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
  late final _repository = widget.repository ?? VehicleRepositoryImpl();
  bool _isPrimary = false;
  bool _submitting = false;
  String? _error;
  Vehicle? _registered;

  @override
  void dispose() {
    _plate.dispose();
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final registration = VehicleRegistration(
      plateNumber: _plate.text,
      nickname: _nickname.text,
      isPrimary: _isPrimary,
    );
    setState(() {
      _submitting = true;
      _error = null;
      _registered = null;
    });

    try {
      final vehicle = await _repository.register(registration);
      if (!mounted) return;
      _plate.clear();
      _nickname.clear();
      setState(() {
        _registered = vehicle;
        _isPrimary = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      final message = switch (error.response?.statusCode) {
        409 => '이미 등록된 차량번호입니다.',
        422 => '차량번호와 별칭을 확인해 주세요.',
        401 => '로그인 정보를 다시 확인해 주세요.',
        _ => '차량 등록에 실패했어요. 연결을 확인하고 다시 시도해 주세요.',
      };
      setState(() => _error = message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = '차량 등록에 실패했어요. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final registered = _registered;
    return Scaffold(
      appBar: AppBar(title: const Text('차량 등록')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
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
              onPressed: _submitting ? null : _register,
              child: const Text('등록'),
            ),
            if (_submitting) const LinearProgressIndicator(),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!)),
            if (registered != null)
              Semantics(
                liveRegion: true,
                child: Text('${registered.plateNumber} 차량을 등록했어요.'),
              ),
          ],
        ),
      ),
    );
  }
}
