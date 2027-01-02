import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/components/catch_field_copy.dart';
import 'package:catch_ui/src/components/catch_field_motion.dart';
import 'package:catch_ui/src/components/catch_field_status.dart';
import 'package:catch_ui/src/components/catch_field_status_indicator.dart';
import 'package:catch_ui/src/components/catch_field_text_lines.dart';
import 'package:catch_ui/src/components/catch_toggle_input.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_control_surface.dart';
import 'package:catch_ui/src/primitives/catch_disclosure_icon.dart';
import 'package:material_ui/material_ui.dart';

class CatchFieldTrailingRow extends StatelessWidget {
  /// Shared clear-action allocation for the native target and its row slot.
  static BoxConstraints get clearTargetConstraints =>
      CatchControlMetrics.squareConstraints(CatchSpacing.s6);

  factory CatchFieldTrailingRow.custom({
    Key? key,
    required Widget child,
    Color? color,
  }) {
    return CatchFieldTrailingRow._(
      key: key,
      builder: (context) {
        final t = CatchTokens.of(context);
        final resolvedColor = color ?? t.ink3;
        return IconTheme(
          data: IconThemeData(color: resolvedColor, size: CatchIconSize.md),
          child: DefaultTextStyle.merge(
            style: CatchTextStyles.bodyInput(context, color: resolvedColor),
            child: child,
          ),
        );
      },
    );
  }

  /// Native text-entry suffix with the field's existing clear/fallback behavior.
  ///
  /// The field keeps InputDecoration.suffixIcon null when neither clear nor
  /// custom content is requested, so an absent suffix reserves no native slot.
  factory CatchFieldTrailingRow.inputSuffix({
    Key? key,
    required TextEditingController controller,
    required String clearTooltip,
    Widget? trailing,
    bool showClearButton = false,
    ValueChanged<String>? onChanged,
  }) => CatchFieldTrailingRow._(
    key: key,
    builder: (context) {
      final t = CatchTokens.of(context);
      final fallback = trailing == null
          ? const SizedBox.shrink()
          : IconTheme(
              data: IconThemeData(color: t.ink3, size: CatchIconSize.md),
              child: DefaultTextStyle.merge(
                style: CatchTextStyles.bodyInput(context, color: t.ink3),
                child: trailing,
              ),
            );
      if (!showClearButton) return fallback;
      return ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (_, value, _) {
          if (value.text.isEmpty) return fallback;
          return IconButton(
            tooltip: clearTooltip,
            icon: Icon(CatchIcons.close, size: CatchIconSize.xs),
            onPressed: () {
              controller.clear();
              onChanged?.call('');
            },
          );
        },
      );
    },
  );

  factory CatchFieldTrailingRow.valueText({
    Key? key,
    required String text,
    int maxLines = 1,
  }) {
    return CatchFieldTrailingRow._(
      key: key,
      builder: (context) {
        final t = CatchTokens.of(context);
        final lines = catchFieldTextLines(context, maxLines);
        return ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: CatchLayout.fieldTrailingValueMaxWidth,
          ),
          child: Text(
            text,
            textAlign: TextAlign.right,
            maxLines: lines.maxLines,
            overflow: lines.overflow,
            style: CatchTextStyles.fieldRowValue(
              context,
              color: t.ink2,
              fontWeight: FontWeight.w400,
            ),
          ),
        );
      },
    );
  }

  factory CatchFieldTrailingRow.fixedChevron({Key? key, Color? color}) =>
      CatchFieldTrailingRow._(
        key: key,
        builder: (context) => CatchDisclosureIcon(color: color),
      );

  factory CatchFieldTrailingRow.rotatingChevron({
    Key? key,
    required bool open,
    Color? color,
  }) => CatchFieldTrailingRow._(
    key: key,
    builder: (context) => AnimatedRotation(
      turns: open ? 0.5 : 0,
      duration: catchFieldMotionDuration(context, CatchMotion.base),
      curve: CatchMotion.standardCurve,
      child: Icon(
        CatchIcons.expand,
        size: CatchFieldTokens.disclosureGlyphExtent,
        color: color ?? CatchTokens.of(context).ink3,
      ),
    ),
  );

  factory CatchFieldTrailingRow.toggle({
    required CatchFieldCopy copy,
    Key? key,
    required bool value,
    required ValueChanged<bool>? onChanged,
    CatchContractFieldConstraints? contract,
    String? contractExemption,
    String? semanticLabel,
    CatchFieldStatus status = CatchFieldStatus.idle,
  }) => CatchFieldTrailingRow._(
    key: key,
    builder: (context) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CatchFieldStatusIndicator(
          savingSemanticLabel: copy.savingSemanticLabel,
          savedSemanticLabel: copy.savedSemanticLabel,
          status: status,
          includeTrailingGap: true,
        ),
        CatchToggleInput(
          value: value,
          contract: contract,
          contractExemption: contractExemption,
          semanticLabel: semanticLabel,
          onChanged: onChanged,
        ),
      ],
    ),
  );

  factory CatchFieldTrailingRow.status({
    required CatchFieldCopy copy,
    Key? key,
    required CatchFieldStatus status,
  }) => CatchFieldTrailingRow._(
    key: key,
    builder: (context) => CatchFieldStatusIndicator(
      savingSemanticLabel: copy.savingSemanticLabel,
      savedSemanticLabel: copy.savedSemanticLabel,
      status: status,
    ),
  );

  factory CatchFieldTrailingRow.clear({
    Key? key,
    required String tooltip,
    required VoidCallback onPressed,
  }) => CatchFieldTrailingRow._(
    key: key,
    builder: (context) => IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.standard,
      padding: EdgeInsets.zero,
      constraints: clearTargetConstraints,
      style: IconButton.styleFrom(
        minimumSize: clearTargetConstraints.smallest,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(
        CatchIcons.clear,
        size: CatchFieldTokens.largeGlyphExtent,
        color: CatchTokens.of(context).ink3,
      ),
      onPressed: onPressed,
    ),
  );

  const CatchFieldTrailingRow._({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => builder(context);
}
