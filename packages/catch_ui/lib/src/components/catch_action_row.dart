// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_dock_action.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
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
  const CatchActionRow({
    super.key,
    this.primary,
    this.secondary,
    this.stacked = false,
  }) : assert(primary != null || secondary != null);

  final CatchDockAction? primary;
  final CatchDockAction? secondary;

  /// Whether the secondary always has its own line above, as on the card of a
  /// wide window.
  final bool stacked;

  /// Whether one of the two is being done.
  static bool isBusy(CatchDockAction? primary, CatchDockAction? secondary) =>
      (primary?.loading ?? false) || (secondary?.loading ?? false);

  @override
  Widget build(BuildContext context) {
    final CatchActionRow(:primary, :secondary) = this;
    // Beside the main action its words start on the content's edge; alone it is
    // outlined and fills the row.
    final secondaryButton = secondary == null
        ? null
        : CatchButton(
            key: secondary.key,
            label: secondary.label,
            onPressed: secondary.pressedWhile(primary?.loading ?? false),
            variant: primary == null
                ? CatchButtonVariant.secondary
                : CatchButtonVariant.quiet,
            foregroundColor: secondary.destructive
                ? CatchTokens.of(context).danger
                : null,
            fullWidth: primary == null,
            status: secondary.loading
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            leading: secondary.icon == null ? null : Icon(secondary.icon),
          );
    final Widget actions;
    if (primary == null) {
      actions = secondaryButton!;
    } else if (secondaryButton == null) {
      actions = CatchPrimaryActionButton(primary);
    } else {
      final primaryButton = CatchPrimaryActionButton(
        primary,
        waits: secondary!.loading,
      );
      final primaryWidth = math.max(
        CatchDockTokens.primaryMinWidth,
        CatchButton(
          label: primary.label,
          onPressed: null,
          leading: primary.icon == null ? null : Icon(primary.icon),
        ).lineWidthOf(context),
      );
      final secondaryWidth = secondaryButton.lineWidthOf(context);
      actions = LayoutBuilder(
        builder: (context, constraints) {
          final row = constraints.maxWidth;
          final fits =
              !stacked &&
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
                    // Only its words take the tap, so nothing beside them does.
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
  const CatchPrimaryActionButton(this.action, {super.key, this.waits = false});

  final CatchDockAction action;

  /// Whether the action beside it is being done.
  final bool waits;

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
      onPressed: action.pressedWhile(waits),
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
