import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';

/// The ring that shows how far a distance reaches, over a map drawn without a
/// map provider. A native map draws its own circle.
class CatchDistanceOverlay extends StatelessWidget {
  const CatchDistanceOverlay({
    super.key,
    this.size = CatchLayout.distanceRingDefaultSize,
    this.fitAvailable = false,
  });

  final double size;

  /// Keeps the ring inside the space there is, [size] at most.
  final bool fitAvailable;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox.square(
        dimension: fitAvailable
            ? math.min(
                size,
                CatchLayout.distanceRingAvailableDiameterFor(
                  constraints.biggest,
                ),
              )
            : size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: t.ink.withValues(alpha: CatchOpacity.distanceRing),
              width: CatchLayout.distanceRingStrokeWidth,
            ),
          ),
        ),
      ),
    );
  }
}
