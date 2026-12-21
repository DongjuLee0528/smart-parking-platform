import 'package:dio/dio.dart';

import '../../../shared/api/api_client.dart';
import '../domain/parking_lot_detail.dart';
import 'models/parking_lot_detail_model.dart';

abstract interface class ParkingLotDetailApi {
  Future<ParkingLotDetail> load(String lotId);
}

class DioParkingLotDetailApi implements ParkingLotDetailApi {
  DioParkingLotDetailApi({Dio? client}) : _client = client ?? apiClient;

  final Dio _client;

  @override
  Future<ParkingLotDetail> load(String lotId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/parking-lots/${Uri.encodeComponent(lotId)}',
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid parking lot detail response');
    }
    final detail = ParkingLotDetailModel.fromJson(data);
    if (detail.id != lotId) {
      throw const FormatException('Unexpected parking lot ID');
    }
    return detail;
  }
}
