import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_count_badge.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:material_ui/material_ui.dart';

/// The grey button a [CatchSearchField] ends in when its list has filters, in
/// the look of the dial code in a phone field. The field places it and leaves
/// its word out when the name being searched needs the room. The chip is
/// shorter than its full-height touch target.
///
/// [CatchSearchField]: CatchSearchField
class CatchSearchFilterButton extends StatelessWidget {
  const CatchSearchFilterButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.count,
    required this.glyphOnly,
    required this.onPressed,
  });

  /// The width the button takes with its word, at the reader's text size.
  static double widthOf(
    BuildContext context, {
    required String label,
    required int count,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: CatchTextStyles.fieldRowValue(
          context,
          color: CatchTokens.of(context).ink,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = CatchComponentLayout.searchFilterButtonWidth(
      label: painter.width,
      count: CatchCountBadge.labelWidth(context, count),
    );
    painter.dispose();
    return width;
  }

  final String label;
  final String? semanticLabel;
  final int count;

  /// Leaves the word out; the screen reader still hears it.
  final bool glyphOnly;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final ink = onPressed == null ? t.ink3 : t.ink;
    final radius = BorderRadius.circular(CatchRadius.xs);
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel ?? label,
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: CatchPlatformTokens.minimumInteractiveExtent,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(color: t.tile, borderRadius: radius),
              child: CatchPressSurface(
                onTap: onPressed,
                shape: RoundedRectangleBorder(borderRadius: radius),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: CatchStartupTokens.authCountryCodeChipHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CatchSpacing.s2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: CatchSpacing.micro6,
                      children: [
                        Icon(
                          CatchIcons.filters,
                          size: CatchIconSize.sm,
                          color: ink,
                        ),
                        if (!glyphOnly)
                          Text(
                            label,
                            style: CatchTextStyles.fieldRowValue(
                              context,
                              color: ink,
                            ),
                          ),
                        if (count > 0) CatchCountBadge.label(count: count),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
