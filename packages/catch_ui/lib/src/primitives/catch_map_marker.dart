import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/foundations/catch_icons.g.dart';
import 'package:material_ui/material_ui.dart';

/// A place on a map: a location glyph in [accent] that casts a soft ink
/// shadow.
///
/// A [selected] marker grows to the selected size and, given a [label],
/// raises a solid flag above the glyph that holds the label in capitals.
/// [size] overrides the glyph size for either state.
///
/// [onTap] makes the marker tappable; null leaves it inert. Only the flag and
/// the glyph take the tap, not the gap between them, so markers set close
/// together on a map stay apart. The marker reads nothing aloud itself:
/// the map that places it names it for screen readers.
///
/// Native map SDKs take markers as bitmaps, painted from the same token
/// metrics, so a marker drawn here and one on a live map match.
class CatchMapMarker extends StatelessWidget {
  const CatchMapMarker({
    super.key,
    required this.accent,
    this.selected = false,
    this.label,
    this.size,
    this.onTap,
  });

  /// The glyph color, such as an activity's pigment.
  final Color accent;
  final bool selected;

  /// The selected flag's text; blank or null shows no flag.
  final String? label;
  final double? size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final glyphSize =
        size ??
        (selected
            ? CatchLayout.activityMapPinSelectedSize
            : CatchLayout.activityMapPinRestingSize);
    final flagLabel = label?.trim().toUpperCase();

    final marker = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (selected && flagLabel != null && flagLabel.isNotEmpty) ...[
          CatchBadge.solidStatus(label: flagLabel),
          const SizedBox(height: CatchSpacing.micro2),
        ],
        Icon(
          CatchIcons.location,
          size: glyphSize,
          color: accent,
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
    final tap = onTap;
    return tap == null ? marker : GestureDetector(onTap: tap, child: marker);
  }
}
