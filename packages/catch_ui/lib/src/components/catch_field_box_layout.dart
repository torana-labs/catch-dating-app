import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_label_text.dart';
import 'package:catch_ui/src/components/catch_field_label_text_mode.dart';
import 'package:catch_ui/src/components/catch_field_motion.dart';
import 'package:catch_ui/src/components/catch_field_support_row.dart';
import 'package:catch_ui/src/components/catch_field_support_row_tone.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// The form field's anatomy: a label above a bordered box, with helper, error
/// or counter text under it.
///
/// A text input and a select both draw through this, so they always match. The
/// owner supplies what goes in the box ([child]) and its state; it keeps
/// focus, validation and semantics. [CatchFieldBoxLayout.open] places the same
/// label and support text around a control with a shape of its own.
class CatchFieldBoxLayout extends StatelessWidget {
  const CatchFieldBoxLayout({
    super.key,
    required this.copy,
    required this.child,
    this.label,
    this.labelMode = CatchFieldLabelTextMode.visible,
    this.labelMaxLines = 1,
    this.leading,
    this.trailing,
    this.supportText,
    this.counterText,
    this.helperTone = CatchFieldSupportRowTone.neutral,
    this.states = const <WidgetState>{},
    this.contentPadding = 0,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  }) : boxed = true;

  /// No box: [child] is a strip of days, a row of choices or a set of photos.
  const CatchFieldBoxLayout.open({
    super.key,
    required this.copy,
    required this.child,
    required String this.label,
    this.labelMode = CatchFieldLabelTextMode.visible,
    this.labelMaxLines = 3,
    this.supportText,
    this.states = const <WidgetState>{},
  }) : leading = null,
       trailing = null,
       counterText = null,
       helperTone = CatchFieldSupportRowTone.neutral,
       contentPadding = 0,
       crossAxisAlignment = CrossAxisAlignment.center,
       boxed = false;

  final CatchFieldLabelTextCopy copy;

  /// The input or value the box holds, or the control itself without one.
  final Widget child;
  final bool boxed;

  /// Drawn above the box, out of the semantics tree: the control in the box
  /// names itself.
  final String? label;
  final CatchFieldLabelTextMode labelMode;
  final int labelMaxLines;

  /// Slots inside the box, either side of [child].
  final Widget? leading;
  final Widget? trailing;

  /// The error, when [states] holds one, or the helper text.
  final String? supportText;
  final String? counterText;
  final CatchFieldSupportRowTone helperTone;

  /// Error, disabled and focused draw the border; an open select counts as
  /// focused.
  final Set<WidgetState> states;

  /// The least room above and below [child], for text on several lines.
  final double contentPadding;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final hasError = states.contains(WidgetState.error);
    final label = this.label?.trim();
    final labelText = label == null || label.isEmpty
        ? null
        : CatchFieldLabelText.inline(
            copy: copy,
            label: label,
            style: CatchTextStyles.supporting(
              context,
              color: hasError ? t.danger : t.ink,
            ).copyWith(fontWeight: FontWeight.w600),
            maxLines: labelMaxLines,
            mode: labelMode.isOptional
                ? CatchFieldLabelTextMode.optional
                : CatchFieldLabelTextMode.visible,
          );
    // The box takes the nested fill inside a tile and otherwise the ground it
    // sits on: white by day, ink at night.
    final fill = switch (CatchRootScope.groundOf(context)) {
      CatchGround.tile ||
      CatchGround.nested ||
      CatchGround.nightTile ||
      CatchGround.nightNested => t.nested,
      _ => t.ground,
    };
    final borderColor = hasError
        ? t.danger
        : states.contains(WidgetState.disabled)
        ? t.line
        : states.contains(WidgetState.focused)
        ? t.ink
        : t.fieldLine;
    final support = supportText?.trim();
    final hasSupport =
        (support != null && support.isNotEmpty) || counterText != null;
    final body = Column(
      key: const ValueKey<String>('catch-field-outlined-entry'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (labelText != null)
          Padding(
            key: const ValueKey<String>('catch-field-label-content'),
            padding: const EdgeInsets.only(
              bottom: CatchFieldTokens.boxLabelGap,
            ),
            child: ExcludeSemantics(child: labelText),
          ),
        if (!boxed)
          SizedBox(width: double.infinity, child: child)
        else
          AnimatedContainer(
            key: const ValueKey<String>('catch-field-input-box'),
            duration: catchFieldMotionDuration(context, CatchFieldTokens.fast),
            curve: CatchFieldTokens.curve,
            constraints: const BoxConstraints(
              minHeight: CatchFieldTokens.boxMinHeight,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: CatchFieldTokens.boxHorizontalPadding,
              vertical: contentPadding,
            ),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(CatchFieldTokens.boxRadius),
              border: Border.all(
                color: borderColor,
                width: CatchFieldTokens.boxBorderWidth,
              ),
            ),
            child: Row(
              crossAxisAlignment: crossAxisAlignment,
              children: [
                if (leading case final slot?) ...[
                  slot,
                  const SizedBox(width: CatchFieldTokens.boxSlotGap),
                ],
                Expanded(child: child),
                if (trailing case final slot?) ...[
                  const SizedBox(width: CatchFieldTokens.boxSlotGap),
                  slot,
                ],
              ],
            ),
          ),
        if (hasSupport) ...[
          const SizedBox(height: CatchFieldTokens.supportingTopGap),
          CatchFieldSupportRow(
            text: support,
            counter: counterText,
            color: hasError
                ? t.danger
                : CatchFieldSupportRow.resolveColor(context, helperTone),
            showErrorIcon: hasError,
          ),
        ],
      ],
    );
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) return body;
    return AnimatedSize(
      duration: catchFieldMotionDuration(context, CatchMotion.base),
      curve: CatchMotion.standardCurve,
      alignment: Alignment.topCenter,
      child: body,
    );
  }
}
