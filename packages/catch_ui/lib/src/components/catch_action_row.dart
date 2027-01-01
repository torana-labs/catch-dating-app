// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_dock_action.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialTapTargetSize;

/// The one or two buttons that end a page or a sheet.
///
/// One fills the row. Beside a [secondary] the [primary] keeps to its label's
/// width at the end edge, and the secondary is text that starts on the
/// content's edge. When a large text size leaves no room for both on a line,
/// the secondary takes its own line above. A [secondary] alone is an outlined
/// button: the way out of something that saves as you go.
///
/// While one of them is being done the other takes no taps. It keeps its look,
/// because faded says that it can't be used at all.
class CatchActionRow extends StatelessWidget {
  const CatchActionRow({super.key, this.primary, this.secondary})
    : assert(primary != null || secondary != null);

  final CatchDockAction? primary;
  final CatchDockAction? secondary;

  /// Whether one of the two is being done.
  static bool isBusy(CatchDockAction? primary, CatchDockAction? secondary) =>
      (primary?.loading ?? false) || (secondary?.loading ?? false);

  @override
  Widget build(BuildContext context) {
    final CatchActionRow(:primary, :secondary) = this;
    final tokens = CatchTokens.of(context);
    final Widget actions;
    if (secondary == null) {
      actions = CatchPrimaryActionButton(primary!);
    } else if (primary == null) {
      actions = CatchButton(
        key: secondary.key,
        label: secondary.label,
        onPressed: secondary.onPressed,
        variant: CatchButtonVariant.secondary,
        foregroundColor: secondary.destructive ? tokens.danger : null,
        fullWidth: true,
        status: secondary.loading
            ? CatchButtonStatus.loading
            : CatchButtonStatus.idle,
        leading: secondary.icon == null ? null : Icon(secondary.icon),
      );
    } else {
      final primaryButton = CatchPrimaryActionButton(primary);
      final secondaryButton = CatchButton.text(
        key: secondary.key,
        label: secondary.label,
        onPressed: secondary.onPressed,
        foregroundColor: secondary.destructive ? tokens.danger : tokens.ink,
        textStyle: CatchTextStyles.buttonMd(context),
        // No padding before the label, so it starts on the content's edge.
        padding: const EdgeInsetsDirectional.only(end: CatchSpacing.s2),
        alignment: AlignmentDirectional.centerStart,
        minimumSize: const Size(0, CatchButtonTokens.largeHeight),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        status: secondary.loading
            ? CatchButtonStatus.loading
            : CatchButtonStatus.idle,
      );
      final primaryWidth = math.max(
        CatchDockTokens.primaryMinWidth,
        CatchButton.minimumLabelWidth(context, primary.label) +
            (primary.icon == null ? 0 : CatchDockTokens.primaryIconReserve),
      );
      final secondaryWidth =
          CatchButton.minimumLabelWidth(context, secondary.label) -
          CatchButtonTokens.largePaddingX * 2;
      actions = LayoutBuilder(
        builder: (context, constraints) {
          final row = constraints.maxWidth;
          final fits =
              primaryWidth <= row * CatchDockTokens.primaryMaxWidthRatio &&
              secondaryWidth + CatchDockTokens.actionGap + primaryWidth <= row;
          return fits
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    secondaryButton,
                    SizedBox(width: primaryWidth, child: primaryButton),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: CatchDockTokens.stackedGap,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: secondaryButton,
                    ),
                    primaryButton,
                  ],
                );
        },
      );
    }
    return AbsorbPointer(absorbing: isBusy(primary, secondary), child: actions);
  }
}

/// The filled button of the main action, as wide as the row it stands in.
class CatchPrimaryActionButton extends StatelessWidget {
  const CatchPrimaryActionButton(
    this.action, {
    super.key,
    this.size = CatchButtonSize.lg,
    this.fullWidth = true,
  });

  final CatchDockAction action;
  final CatchButtonSize size;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final accent =
        action.accentColor == null &&
            action.emphasis == CatchDockActionEmphasis.accent
        ? CatchRootScope.maybeOf(context)?.format ?? CatchFormat.games
        : null;
    return CatchButton(
      key: action.key,
      label: action.label,
      onPressed: action.onPressed,
      size: size,
      fullWidth: fullWidth,
      accentColor: action.accentColor,
      backgroundColor: accent?.accent,
      foregroundColor: accent?.ink,
      status: action.loading
          ? CatchButtonStatus.loading
          : CatchButtonStatus.idle,
      leading: action.icon == null ? null : Icon(action.icon),
    );
  }
}
