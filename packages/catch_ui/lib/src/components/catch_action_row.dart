import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_dock_action.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:flutter/widgets.dart';

/// Two buttons side by side, or the one of them that is there: at the end of a
/// page or a sheet, and inside one.
///
/// The default is a main action with a quiet one. Alone the [primary] fills the
/// row. Beside a [secondary] it keeps to its label's width at the end edge, and
/// the secondary is text that starts on the content's edge. A [secondary]
/// alone is an outlined button: the way out of something that saves as you go.
/// [CatchActionRow.equal] is for two that weigh the same.
///
/// They share a line while both labels fit on it. Else one stands over the
/// other. In a column wider than 600 a main action with a quiet one still
/// stands at the column's two edges, because neither of them stretches. One
/// alone, and equal ones, keep to its first 600.
///
/// While a main or a quiet action is being done the other takes no taps. It
/// keeps its look, because faded says that it can't be used at all. Equal ones,
/// and a secondary with [CatchDockActionEmphasis.quiet], are jobs of their own,
/// so none waits for another.
class CatchActionRow extends StatelessWidget {
  const CatchActionRow({super.key, this.primary, this.secondary})
    : assert(primary != null || secondary != null),
      _equal = null;

  /// Buttons that weigh the same, each with an equal share of the row. They are
  /// outlined; the one at [filled] is filled, as the one most people want or the
  /// one that holds now. One with [CatchDockActionEmphasis.quiet] is words.
  const CatchActionRow.equal(
    List<CatchDockAction> actions, {
    super.key,
    int? filled,
  }) : primary = null,
       secondary = null,
       _equal = (actions: actions, filled: filled);

  final CatchDockAction? primary;
  final CatchDockAction? secondary;
  final ({List<CatchDockAction> actions, int? filled})? _equal;

  /// Whether one of the two is being done.
  static bool isBusy(CatchDockAction? primary, CatchDockAction? secondary) =>
      (primary?.loading ?? false) || (secondary?.loading ?? false);

  @override
  Widget build(BuildContext context) {
    final CatchActionRow(:primary, :secondary, _equal: equal) = this;
    final actions = equal?.actions ?? [?secondary, ?primary];
    final filled = equal == null
        ? (primary == null ? null : actions.length - 1)
        : equal.filled;
    final beside = primary != null && secondary != null;
    final busy =
        beside &&
        secondary.emphasis != CatchDockActionEmphasis.quiet &&
        isBusy(primary, secondary);
    final looks = <(CatchDockAction, CatchButtonVariant, CatchFormat?)>[
      for (final (index, action) in actions.indexed)
        switch (action.emphasis) {
          // The one beside the main action is words, as a quiet one always is.
          _ when beside && index == 0 => (
            action,
            CatchButtonVariant.quiet,
            null,
          ),
          CatchDockActionEmphasis.quiet => (
            action,
            CatchButtonVariant.quiet,
            null,
          ),
          _ when index != filled => (
            action,
            CatchButtonVariant.secondary,
            null,
          ),
          CatchDockActionEmphasis.accent => (
            action,
            CatchButtonVariant.primary,
            CatchRootScope.maybeOf(context)?.format ?? CatchFormat.games,
          ),
          CatchDockActionEmphasis.primary => (
            action,
            CatchButtonVariant.primary,
            null,
          ),
        },
    ];
    final buttons = [
      for (final (action, variant, accent) in looks)
        CatchButton(
          key: action.key,
          label: action.label,
          onPressed: action.pressedWhile(busy && !action.loading),
          variant: variant,
          fullWidth: variant != CatchButtonVariant.quiet,
          backgroundColor: accent?.accent,
          foregroundColor: action.destructive
              ? CatchTokens.of(context).danger
              : accent?.ink,
          status: action.loading
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          leading: action.icon == null ? null : Icon(action.icon),
          trailing: action.opens ? CatchIcon(CatchIcons.openExternal) : null,
        ),
    ];
    final Widget row;
    if (equal != null) {
      row = CatchStack(
        direction: CatchStackDirection.row,
        equal: true,
        children: buttons,
      );
    } else if (!beside) {
      row = buttons.single;
    } else {
      // The quiet one's words start on the content's edge.
      final [quiet, main] = buttons;
      final quietWidth = quiet.lineWidthOf(context);
      final mainWidth = math.max(
        CatchDockTokens.primaryMinWidth,
        main.lineWidthOf(context),
      );
      row = AbsorbPointer(
        absorbing: busy,
        child: LayoutBuilder(
          builder: (context, constraints) =>
              quietWidth + CatchDockTokens.actionGap + mainWidth <=
                  constraints.maxWidth
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    quiet,
                    SizedBox(width: mainWidth, child: main),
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
                      child: quiet,
                    ),
                    main,
                  ],
                ),
        ),
      );
    }
    if (beside) return row;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CatchButtonTokens.fillMaxWidth,
        ),
        child: row,
      ),
    );
  }
}
