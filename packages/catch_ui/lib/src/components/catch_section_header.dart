import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_kicker_text.dart';
import 'package:material_ui/material_ui.dart';

/// A section's kicker heading, count and trailing action.
class CatchSectionHeader extends StatelessWidget {
  /// Count-bearing kicker with a separate trailing lane at large text scales.
  const CatchSectionHeader.kicker({
    super.key,
    required this.title,
    required this.color,
    this.count,
    this.trailing,
    this.textVariant = CatchKickerTextVariant.md,
  });

  final String? title;
  final Object? count;
  final Color color;
  final CatchKickerTextVariant textVariant;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    final t = CatchTokens.of(context);
    final displayText = title?.trim();
    final hasText = displayText != null && displayText.isNotEmpty;
    final displayCount = count?.toString().trim();
    final hasCount = displayCount != null && displayCount.isNotEmpty;
    if (hasText && !hasCount && trailing == null) {
      return Semantics(
        header: true,
        child: CatchKickerText(
          label: displayText,
          color: color,
          variant: textVariant,
          maxLines: null,
        ),
      );
    }
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (hasText)
          Expanded(
            child: CatchKickerText(
              label: displayText,
              color: color,
              variant: textVariant,
              maxLines: null,
            ),
          )
        else
          const Spacer(),
        if (hasCount) ...[
          if (hasText) const SizedBox(width: CatchFieldTokens.sectionHeaderGap),
          Text(
            displayCount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: CatchTextStyles.sectionCount(context, color: t.ink3),
          ),
        ],
        if (trailing != null) ...[
          if (hasText || hasCount)
            const SizedBox(width: CatchFieldTokens.sectionHeaderGap),
          DefaultTextStyle.merge(
            style: CatchTextStyles.sectionCount(context, color: t.ink3),
            child: trailing,
          ),
        ],
      ],
    );
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    final responsiveHeader = largeText && trailing != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  if (hasText)
                    Expanded(
                      child: CatchKickerText(
                        label: displayText,
                        color: color,
                        variant: textVariant,
                        maxLines: null,
                      ),
                    )
                  else
                    const Spacer(),
                  if (hasCount) ...[
                    if (hasText)
                      const SizedBox(width: CatchFieldTokens.sectionHeaderGap),
                    Flexible(
                      child: Text(
                        displayCount,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: CatchTextStyles.sectionCount(
                          context,
                          color: t.ink3,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: CatchSpacing.s2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: DefaultTextStyle.merge(
                  style: CatchTextStyles.sectionCount(context, color: t.ink3),
                  child: trailing,
                ),
              ),
            ],
          )
        : header;
    return hasText
        ? Semantics(header: true, child: responsiveHeader)
        : responsiveHeader;
  }
}
