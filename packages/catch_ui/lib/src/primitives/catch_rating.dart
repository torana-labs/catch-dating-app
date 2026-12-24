import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_tooltip.dart';
import 'package:material_ui/material_ui.dart';

/// The star size of a read-only [CatchRating].
enum CatchRatingSize {
  /// 13: the stars beside a review or an average in a list row.
  sm,

  /// 16: a rating that stands on its own line.
  md,
}

/// Stars out of five, to show a score or to give one.
///
/// [CatchRating] shows a score. Without a [label] the stars are decorative
/// and hidden from screen readers, for a row that already reads the score
/// aloud; with one they read as a single image, such as "4 out of 5".
///
/// [CatchRating.input] gives one: five stars a person taps, each a button
/// named by [optionLabelBuilder]. The stars up to the chosen one fill.
///
/// Stars are ink data, so they never take an activity color: a chosen star
/// is filled in ink and an empty one is an outline in the second line
/// color. React's
/// `CatchRating` and `CatchStarInput` draw the same two recipes.
class CatchRating extends StatelessWidget {
  /// A read-only score.
  const CatchRating({
    super.key,
    required this.value,
    this.label,
    this.size = CatchRatingSize.sm,
  }) : onChanged = null,
       optionLabelBuilder = null,
       optionHintBuilder = null,
       optionKeyBuilder = null,
       enabled = false,
       alignment = MainAxisAlignment.start;

  /// Five tappable stars for choosing a score.
  const CatchRating.input({
    super.key,
    required this.value,
    required ValueChanged<int> this.onChanged,
    required String Function(int stars) this.optionLabelBuilder,
    this.optionHintBuilder,
    this.optionKeyBuilder,
    this.enabled = true,
    this.alignment = MainAxisAlignment.center,
  }) : label = null,
       size = CatchRatingSize.md;

  /// How many stars a rating has.
  static const int starCount = 5;

  /// Filled stars, clamped to 0 to 5. An input shows 0 before a choice.
  final int value;

  /// The score read aloud, such as "4 out of 5". Null leaves a read-only
  /// rating decorative.
  final String? label;

  /// The star size of a read-only rating. An input always draws large stars
  /// for its tap targets.
  final CatchRatingSize size;

  /// Called with the chosen stars, 1 to 5. Null for a read-only rating.
  final ValueChanged<int>? onChanged;

  /// The accessible name of each choice, such as "Rate 4 stars".
  final String Function(int stars)? optionLabelBuilder;

  /// A short hint shown on hover or long press over each choice, such as
  /// "4 stars". Null shows none.
  final String Function(int stars)? optionHintBuilder;

  /// A key for each choice, for tests and analytics.
  final Key Function(int stars)? optionKeyBuilder;

  /// Whether an input takes taps. A disabled input keeps its stars.
  final bool enabled;

  /// Where an input's stars sit on its line: centered in a sheet, or at the
  /// leading edge under a title.
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final filled = value.clamp(0, starCount);

    final labelFor = optionLabelBuilder;
    final change = onChanged;
    if (labelFor == null || change == null) {
      final extent = switch (size) {
        CatchRatingSize.sm => CatchIconSize.rating,
        CatchRatingSize.md => CatchIconSize.xs,
      };
      final stars = ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < starCount; i += 1)
              CustomPaint(
                size: Size.square(extent),
                painter: _StarPainter(
                  color: i < filled ? t.ink : t.line2,
                  filled: i < filled,
                ),
              ),
          ],
        ),
      );
      final reading = label;
      if (reading == null) return stars;
      return Semantics(label: reading, image: true, child: stars);
    }

    return Row(
      mainAxisAlignment: alignment,
      children: [
        for (var i = 0; i < starCount; i += 1)
          CatchTooltip(
            message: optionHintBuilder?.call(i + 1) ?? '',
            child: Semantics(
              // The press surface names itself; two buttons here would leave
              // the one a person can press without a name.
              button: enabled ? null : true,
              enabled: enabled,
              label: enabled ? null : labelFor(i + 1),
              selected: filled == i + 1,
              child: CatchSurface(
                key: optionKeyBuilder?.call(i + 1),
                block: CatchSurfaceBlock.plain,
                onPress: enabled ? () => change(i + 1) : null,
                semanticLabel: labelFor(i + 1),
                child: Padding(
                  padding: CatchInsets.inlineHorizontalTight,
                  child: CustomPaint(
                    size: const Size.square(CatchSpacing.s10),
                    painter: _StarPainter(
                      color: i < filled ? t.ink : t.line2,
                      filled: i < filled,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One star on React's 24-unit grid (`starGlyphPath`): an outline, filled
/// when [filled]. The icon font has only the outline star.
class _StarPainter extends CustomPainter {
  const _StarPainter({required this.color, required this.filled});

  final Color color;
  final bool filled;

  /// The star's corners on the 24-unit grid, from React's `starGlyphPath`.
  static const List<Offset> _points = [
    Offset(12, 3),
    Offset(14.7, 8.6),
    Offset(20.8, 9.5),
    Offset(16.4, 13.8),
    Offset(17.4, 19.9),
    Offset(12, 17),
    Offset(6.6, 19.9),
    Offset(7.6, 13.8),
    Offset(3.2, 9.5),
    Offset(9.3, 8.6),
  ];

  static const double _grid = 24;
  static const double _stroke = 1.75;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / _grid;
    final path = Path()
      ..addPolygon([for (final point in _points) point * scale], true);
    if (filled) {
      canvas.drawPath(path, Paint()..color = color);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke * scale
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}
