// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_baseline_overhang_layout.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:catch_ui/src/components/catch_section_action.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_disclosure_icon.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// A title and the one thing at its end: a link or a fact.
///
/// The title is a heading to a screen reader. `CatchSection` draws its heading
/// with this and `CatchSheet` its title, so a link beside either looks the
/// same and ends at the same edge.
class CatchSectionHeader extends StatelessWidget {
  const CatchSectionHeader(
    this.title, {
    super.key,
    required this.variant,
    this.action,
  });

  final String title;
  final CatchTextVariant variant;
  final CatchSectionAction? action;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    final fact = action != null && action.isFact ? action.label : null;
    final link = fact == null ? action : null;
    final heading = Semantics(
      header: true,
      child: CatchText(title, variant: variant),
    );
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    final linkStyle = CatchTextStyles.sectionAction(context);
    final factStyle = CatchTextStyles.sectionAction(
      context,
      color: CatchTokens.of(context).ink2,
    );
    if (action == null) return heading;
    return CatchOverhangFitLayout(
      builder: (context, constraints) {
        final titleWidth = CatchText.lineWidth(context, title, variant);
        final endWidth =
            catchIndexRowTitleWidth(context, action.label, linkStyle) +
            (action.opens && CatchDisclosureIcon.shownIn(context)
                ? CatchSpacing.s1 + CatchDisclosureIcon.width
                : 0);
        // The end drops under the title before it squeezes it. A link of up to
        // half the line may sit beside a title that wraps, except at large
        // text.
        final fits =
            titleWidth + CatchSpacing.s3 + endWidth <= constraints.maxWidth;
        final drops =
            largeText ||
            !(fits || link != null && endWidth <= constraints.maxWidth / 2);
        // The link reads at the row title's size in regular weight, in ink. On
        // the title's line it ends at the edge, in line with what is under it,
        // so all of its side padding sits on the title's side and the target
        // keeps its width.
        final button = link == null
            ? null
            : CatchButton.text(
                label: link.label,
                onPressed: link.onPressed,
                trailing: link.opens && CatchDisclosureIcon.shownIn(context)
                    ? const CatchDisclosureIcon()
                    : null,
                leadingGap: CatchSpacing.s1,
                textStyle: linkStyle,
                padding: drops
                    ? const EdgeInsets.symmetric(
                        horizontal: CatchButtonTokens.smallPaddingX,
                      )
                    : EdgeInsetsDirectional.only(
                        // Tight against a long title, the target gives up room
                        // first.
                        start: fits
                            ? math.min(
                                CatchButtonTokens.smallPaddingX * 2,
                                constraints.maxWidth - titleWidth - endWidth,
                              )
                            : CatchButtonTokens.smallPaddingX * 2,
                      ),
                minimumSize: const Size(0, CatchButtonTokens.smallHeight),
              );
        if (drops) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: CatchSpacing.s1,
            children: [
              heading,
              if (button != null)
                // Moved back by its own leading padding, so its label lines up
                // with the title; its target extends outward instead.
                Transform.translate(
                  offset: Offset(
                    Directionality.of(context) == TextDirection.rtl
                        ? CatchButtonTokens.smallPaddingX
                        : -CatchButtonTokens.smallPaddingX,
                    0,
                  ),
                  child: button,
                )
              else
                // On a line of its own a fact is a sentence, so it reads as
                // one.
                CatchText(
                  fact!,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
            ],
          );
        }
        return CatchOverhangStack(
          direction: Axis.horizontal,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: button == null ? CatchSpacing.s3 : 0,
          children: [
            Expanded(child: heading),
            if (button != null)
              // The label sits on the title's baseline. Its 48 px target
              // overhangs the title line instead of making it taller, so what
              // has a link starts where anything without one does.
              CatchBaselineOverhangLayout(child: button)
            else
              Text(fact!, style: factStyle),
          ],
        );
      },
    );
  }
}
