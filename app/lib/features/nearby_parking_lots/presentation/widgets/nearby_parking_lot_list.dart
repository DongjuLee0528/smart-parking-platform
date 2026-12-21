import 'package:flutter/material.dart';

import '../../../parking_lot_details/data/parking_lot_detail_api.dart';
import '../../../parking_lot_details/presentation/parking_lot_detail_page.dart';
import '../../domain/parking_lot_summary.dart';

class NearbyParkingLotList extends StatelessWidget {
  const NearbyParkingLotList({super.key, required this.items, this.detailApi});

  final List<ParkingLotSummary> items;
  final ParkingLotDetailApi? detailApi;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final lot = items[index];
        final meters = lot.distanceMeters;
        return ListTile(
          title: Text(lot.name),
          subtitle: Text(
            '${lot.address}\n${lot.realtimeAvailable ? '실시간 정보 제공' : '실시간 정보 미제공'}',
          ),
          isThreeLine: true,
          trailing: meters == null ? null : Text(
            meters < 1000 ? '${meters.round()} m' : '${(meters / 1000).toStringAsFixed(1)} km',
          ),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => ParkingLotDetailLoaderPage(summary: lot, api: detailApi)),
          ),
        );
      },
    );
  }
}
