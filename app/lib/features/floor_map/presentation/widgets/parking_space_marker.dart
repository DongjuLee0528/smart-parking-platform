import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../occupancy/domain/occupancy_state.dart';
import '../../../occupancy/presentation/widgets/occupancy_state_badge.dart';
import '../../domain/floor_map_snapshot.dart';

class ParkingSpaceMarker extends StatelessWidget {
  const ParkingSpaceMarker({super.key, required this.space, this.onTap, this.unconfirmed = false});

  final FloorMapSpace space;
  final VoidCallback? onTap;
  final bool unconfirmed;

  @override
  Widget build(BuildContext context) {
    final state = unconfirmed ? OccupancyState.unknown : space.state;
    return Semantics(
      label: '${space.number} ${state.label}',
      button: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: FittedBox(
          fit: BoxFit.contain,
          child: Icon(state.icon, color: state.color, size: 24),
        ),
      ),
    );
  }
}

class ParkingSpaceOverlay extends StatelessWidget {
  const ParkingSpaceOverlay({super.key, required this.spaces, this.onSpaceSelected,
    this.unconfirmedSpaceIds = const {}});

  final List<FloorMapSpace> spaces;
  final ValueChanged<FloorMapSpace>? onSpaceSelected;
  final Set<String> unconfirmedSpaceIds;

  @override
  Widget build(BuildContext context) {
    final visible = spaces.where((space) => space.active && space.mapPolygon.length >= 3).toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: onSpaceSelected == null ? null : (details) {
            for (final space in visible.reversed) {
              if (_spacePath(space, size).contains(details.localPosition)) {
                onSpaceSelected?.call(space);
                break;
              }
            }
          },
          child: Stack(
            clipBehavior: Clip.hardEdge,
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _SpacePainter(visible, unconfirmedSpaceIds)),
              for (final space in visible) _positionedMarker(space, size),
            ],
          ),
        );
      },
    );
  }

  Widget _positionedMarker(FloorMapSpace space, Size size) {
    final points = space.mapPolygon;
    final left = points.map((point) => point.x * size.width).reduce(math.min);
    final right = points.map((point) => point.x * size.width).reduce(math.max);
    final top = points.map((point) => point.y * size.height).reduce(math.min);
    final bottom = points.map((point) => point.y * size.height).reduce(math.max);
    final markerSize = math.min(24.0, math.min(right - left, bottom - top));
    return Positioned(
      left: (left + right - markerSize) / 2,
      top: (top + bottom - markerSize) / 2,
      width: markerSize,
      height: markerSize,
      child: ParkingSpaceMarker(
        key: ValueKey('parking-space-${space.id}'),
        space: space,
        unconfirmed: unconfirmedSpaceIds.contains(space.id),
        onTap: onSpaceSelected == null ? null : () => onSpaceSelected?.call(space),
      ),
    );
  }
}

Path _spacePath(FloorMapSpace space, Size size) => Path()..addPolygon([
  for (final point in space.mapPolygon)
    Offset(point.x * size.width, point.y * size.height),
], true);

class _SpacePainter extends CustomPainter {
  const _SpacePainter(this.spaces, this.unconfirmedSpaceIds);

  final List<FloorMapSpace> spaces;
  final Set<String> unconfirmedSpaceIds;

  @override
  void paint(Canvas canvas, Size size) {
    for (final space in spaces) {
      final path = _spacePath(space, size);
      final color = (unconfirmedSpaceIds.contains(space.id)
          ? OccupancyState.unknown : space.state).color;
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawPath(path, Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5);
    }
  }

  @override
  bool shouldRepaint(covariant _SpacePainter oldDelegate) =>
      oldDelegate.spaces != spaces || oldDelegate.unconfirmedSpaceIds != unconfirmedSpaceIds;
}
