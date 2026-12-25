import 'package:flutter/material.dart';

import '../../domain/entities/vehicle.dart';

class VehicleList extends StatelessWidget {
  const VehicleList({
    super.key,
    required this.vehicles,
    this.onEdit,
    this.onDelete,
  });

  final List<Vehicle> vehicles;
  final ValueChanged<Vehicle>? onEdit;
  final ValueChanged<Vehicle>? onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final vehicle in vehicles)
          ListTile(
            key: ValueKey('vehicle-${vehicle.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(vehicle.plateNumber),
            subtitle: Text([
              if (vehicle.nickname.isNotEmpty) vehicle.nickname,
              if (vehicle.isPrimary) '대표 차량',
            ].join(' · ')),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: '${vehicle.plateNumber} 수정',
                  onPressed: onEdit == null ? null : () => onEdit?.call(vehicle),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: '${vehicle.plateNumber} 삭제',
                  onPressed: onDelete == null ? null : () => onDelete?.call(vehicle),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
