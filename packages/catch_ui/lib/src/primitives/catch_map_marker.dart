import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// A place on a map: a dot in its event [format] colour inside a ground ring,
/// with its [label] in a pill to the right.
///
/// A [selected] marker has a larger dot and its pill takes the format colour.
/// A label longer than [maxLabelWidth] ends in an ellipsis; a blank or null
/// one draws the dot alone.
///
/// The dot's centre is the place: it sits [anchorX] from the marker's left
/// edge and halfway down, whatever the label. With [labelBefore] the label is
/// on the other side, and that distance is from the right edge.
///
/// [onTap] makes the dot and the pill tappable, over at least the platform's
/// minimum target; null leaves the marker inert. The marker reads nothing
/// aloud itself: the map that places it names it for screen readers.
///
/// Native map SDKs take markers as bitmaps. `CatchMapPinRaster` paints those
/// from the same decorations and metrics, so a marker drawn here and one on a
/// live map match.
class CatchMapMarker extends StatelessWidget {
  const CatchMapMarker({
    super.key,
    required this.format,
    this.selected = false,
    this.label,
    this.maxLabelWidth = labelMaxWidth,
    this.labelBefore = false,
    this.onTap,
  });

  /// The event format whose colour fills the dot, and the pill when
  /// [selected].
  final CatchFormat format;
  final bool selected;

  /// A short name beside the dot: "Trivia · Tue", "Carter Road gate".
  final String? label;

  /// The widest the label's pill grows at the standard text size.
  final double maxLabelWidth;

  /// Puts the label on the dot's left, for a place near a map's right edge.
  final bool labelBefore;
  final VoidCallback? onTap;

  static const double _dot = 16;
  static const double _dotSelected = 22;
  static const double _ring = 3;

  /// The default [maxLabelWidth].
  static const double labelMaxWidth = CatchLayout.mapMarkerLabelMaxWidth;

  /// Between the dot's ring and the pill.
  static const double labelGap = CatchSpacing.micro6;

  /// The pill's height, at every text size.
  static const double labelHeight = GeneratedCatchSizeTokens.badgeMd;

  /// Inside the pill, on each side of the label.
  static const double labelPadding = CatchSpacing.micro10;

  /// The dot's diameter with its ring.
  static double dotExtent({required bool selected}) =>
      _ring * 2 + (selected ? _dotSelected : _dot);

  /// From the marker's left edge to the dot's centre, the place it marks.
  static double anchorX({required bool selected}) =>
      dotExtent(selected: selected) / 2;

  /// The dot: the format colour inside a [ground] ring, over a soft shadow.
  static BoxDecoration dotDecoration(
    CatchFormat format, {
    required Color ground,
  }) => BoxDecoration(
    shape: BoxShape.circle,
    color: format.accent,
    border: Border.all(
      color: ground,
      width: _ring,
      strokeAlign: BorderSide.strokeAlignInside,
    ),
    boxShadow: CatchElevation.mapPin,
  );

  /// The label's pill: [ground] at rest, the format colour when [selected].
  static BoxDecoration labelDecoration(
    CatchFormat format, {
    required Color ground,
    required bool selected,
  }) => BoxDecoration(
    color: selected ? format.accent : ground,
    borderRadius: BorderRadius.circular(CatchRadius.pill),
    boxShadow: CatchElevation.mapPin,
  );

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final label = this.label?.trim() ?? '';
    final dotExtent = CatchMapMarker.dotExtent(selected: selected);

    final marker = ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: labelGap,
        // Left and right on the map, whichever way the language reads.
        textDirection: labelBefore ? TextDirection.rtl : TextDirection.ltr,
        children: [
          DecoratedBox(
            decoration: dotDecoration(format, ground: t.ground),
            child: SizedBox.square(dimension: dotExtent),
          ),
          if (label.isNotEmpty)
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: labelHeight,
                  maxHeight: labelHeight,
                  maxWidth: MediaQuery.textScalerOf(
                    context,
                  ).scale(maxLabelWidth),
                ),
                child: DecoratedBox(
                  decoration: labelDecoration(
                    format,
                    ground: t.ground,
                    selected: selected,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: labelPadding,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: selected ? format.ink : t.ink),
                        child: CatchText(
                          label,
                          variant: CatchTextVariant.labelKicker,
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return marker;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: CatchPlatformTokens.minimumInteractiveExtent,
          minHeight: CatchPlatformTokens.minimumInteractiveExtent,
        ),
        child: Align(
          alignment: labelBefore ? Alignment.centerRight : Alignment.centerLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: marker,
        ),
      ),
    );
  }
}
