import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Activity-pigment map pin with an optional selected data flag.
class ActivityMapPin extends StatelessWidget {
  const ActivityMapPin({
    super.key,
    required this.activityKind,
    this.selected = false,
    this.label,
    this.size,
  });

  final ActivityKind activityKind;
  final bool selected;
  final String? label;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final activity = ActivityPalette.resolve(context, activityKind);
    final pinSize =
        size ??
        (selected
            ? CatchLayout.activityMapPinSelectedSize
            : CatchLayout.activityMapPinRestingSize);
    final flagLabel = label?.trim().toUpperCase();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (selected && flagLabel != null && flagLabel.isNotEmpty) ...[
          CatchBadge.solidStatus(label: flagLabel),
          const SizedBox(height: CatchSpacing.micro2),
        ],
        Icon(
          CatchIcons.location,
          size: pinSize,
          color: activity.accent,
          shadows: [
            Shadow(
              color: t.ink.withValues(alpha: CatchOpacity.activityMapPinShadow),
              blurRadius: CatchLayout.activityMapPinShadowBlur,
              offset: const Offset(0, CatchLayout.activityMapPinShadowDy),
            ),
          ],
        ),
      ],
    );
  }
}
