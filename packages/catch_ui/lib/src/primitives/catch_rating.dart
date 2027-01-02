import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_tooltip.dart';
import 'package:material_ui/material_ui.dart';

/// Stars out of five, to give a score.
///
/// Five stars a person taps, each a button named by [optionLabelBuilder].
/// The stars up to the chosen one fill.
///
/// Stars are ink data, so they never take an activity color: a chosen star
/// is filled in ink and an empty one is an outline in the second line
/// color. React's `CatchStarInput` draws the same recipe.
class CatchRating extends StatelessWidget {
  /// Five tappable stars for choosing a score.
  const CatchRating.input({
    super.key,
    required this.value,
    required this.onChanged,
    required this.optionLabelBuilder,
    this.optionHintBuilder,
    this.optionKeyBuilder,
    this.enabled = true,
    this.alignment = MainAxisAlignment.center,
  });

  /// How many stars a rating has.
  static const int starCount = 5;

  /// Filled stars, clamped to 0 to 5. It shows 0 before a choice.
  final int value;

  /// Called with the chosen stars, 1 to 5.
  final ValueChanged<int> onChanged;

  /// The accessible name of each choice, such as "Rate 4 stars".
  final String Function(int stars) optionLabelBuilder;

  /// A short hint shown on hover or long press over each choice, such as
  /// "4 stars". Null shows none.
  final String Function(int stars)? optionHintBuilder;

  /// A key for each choice, for tests and analytics.
  final Key Function(int stars)? optionKeyBuilder;

  /// Whether it takes taps. When disabled it keeps its stars.
  final bool enabled;

  /// Where the stars sit on their line: centered in a sheet, or at the
  /// leading edge under a title.
  final MainAxisAlignment alignment;

  void _choose(int stars) {
    if (stars != value) catchSelectionHaptic();
    onChanged(stars);
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final filled = value.clamp(0, starCount);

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
              label: enabled ? null : optionLabelBuilder(i + 1),
              selected: filled == i + 1,
              child: CatchSurface(
                key: optionKeyBuilder?.call(i + 1),
                block: CatchSurfaceBlock.plain,
                onPress: enabled ? () => _choose(i + 1) : null,
                semanticLabel: optionLabelBuilder(i + 1),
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
