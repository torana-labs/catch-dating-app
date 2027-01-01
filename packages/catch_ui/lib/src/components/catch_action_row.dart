// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_dock_action.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_line_width.dart';
import 'package:flutter/widgets.dart';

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
    final Widget actions;
    if (secondary == null) {
      actions = CatchPrimaryActionButton(primary!);
    } else if (primary == null) {
      actions = _secondaryButton(
        context,
        secondary,
        variant: CatchButtonVariant.secondary,
        fullWidth: true,
      );
    } else {
      final primaryButton = CatchPrimaryActionButton(primary);
      final secondaryButton = _secondaryButton(context, secondary);
      final primaryWidth = math.max(
        CatchDockTokens.primaryMinWidth,
        primaryButton.lineWidthOf(context),
      );
      final secondaryWidth = secondaryButton.lineWidthOf(context);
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
                  children: [secondaryButton, primaryButton],
                );
        },
      );
    }
    return AbsorbPointer(absorbing: isBusy(primary, secondary), child: actions);
  }

  /// The button of the action beside the main one: words that start on the
  /// content's edge, or an outlined button that fills the row it has alone.
  static CatchButton _secondaryButton(
    BuildContext context,
    CatchDockAction action, {
    CatchButtonVariant variant = CatchButtonVariant.quiet,
    bool fullWidth = false,
  }) => CatchButton(
    key: action.key,
    label: action.label,
    onPressed: action.onPressed,
    variant: variant,
    foregroundColor: action.destructive ? CatchTokens.of(context).danger : null,
    fullWidth: fullWidth,
    status: action.loading ? CatchButtonStatus.loading : CatchButtonStatus.idle,
    leading: action.icon == null ? null : Icon(action.icon),
  );
}

/// The filled button of the main action, as wide as the row it stands in.
class CatchPrimaryActionButton extends StatelessWidget
    implements CatchLineWidth {
  const CatchPrimaryActionButton(this.action, {super.key});

  final CatchDockAction action;

  @override
  bool get fullWidth => true;

  @override
  bool get bare => false;

  @override
  double lineWidthOf(BuildContext context) =>
      _button(context).lineWidthOf(context);

  @override
  double leastLineWidthOf(BuildContext context) =>
      _button(context).leastLineWidthOf(context);

  @override
  Widget build(BuildContext context) => _button(context);

  CatchButton _button(BuildContext context) {
    final accent =
        action.accentColor == null &&
            action.emphasis == CatchDockActionEmphasis.accent
        ? CatchRootScope.maybeOf(context)?.format ?? CatchFormat.games
        : null;
    return CatchButton(
      key: action.key,
      label: action.label,
      onPressed: action.onPressed,
      fullWidth: true,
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
