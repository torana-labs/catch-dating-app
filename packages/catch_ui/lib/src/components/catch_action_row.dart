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
/// other. In a column wider than 600 they keep to its first 600.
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
    final CatchActionRow(:primary, :secondary) = this;
    final Widget actions;
    if (_equal case (actions: final equal, :final filled)) {
      actions = CatchStack(
        direction: CatchStackDirection.row,
        equal: true,
        children: [
          for (final (index, action) in equal.indexed)
            _buttonOf(
              context,
              action,
              variant: index == filled
                  ? CatchButtonVariant.primary
                  : CatchButtonVariant.secondary,
              waits: false,
              fills: true,
            ),
        ],
      );
    } else {
      actions = AbsorbPointer(
        absorbing: !_apart(secondary) && isBusy(primary, secondary),
        child: _mainAndQuiet(context, primary, secondary),
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CatchButtonTokens.fillMaxWidth,
        ),
        child: actions,
      ),
    );
  }
}

bool _apart(CatchDockAction? action) =>
    action?.emphasis == CatchDockActionEmphasis.quiet;

Widget _mainAndQuiet(
  BuildContext context,
  CatchDockAction? primary,
  CatchDockAction? secondary,
) {
  // Beside the main action its words start on the content's edge; alone it is
  // outlined and fills the row.
  final secondaryButton = secondary == null
      ? null
      : _buttonOf(
          context,
          secondary,
          variant: primary == null
              ? CatchButtonVariant.secondary
              : CatchButtonVariant.quiet,
          waits: !_apart(secondary) && (primary?.loading ?? false),
          fills: primary == null,
        );
  if (primary == null) return secondaryButton!;
  if (secondaryButton == null) return CatchPrimaryActionButton(primary);
  final primaryButton = CatchPrimaryActionButton(
    primary,
    waits: !_apart(secondary) && secondary!.loading,
  );
  final primaryWidth = math.max(
    CatchDockTokens.primaryMinWidth,
    _buttonOf(
      context,
      primary,
      variant: CatchButtonVariant.primary,
      waits: false,
      fills: false,
    ).lineWidthOf(context),
  );
  final secondaryWidth = secondaryButton.lineWidthOf(context);
  return LayoutBuilder(
    builder: (context, constraints) =>
        secondaryWidth + CatchDockTokens.actionGap + primaryWidth <=
            constraints.maxWidth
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
          ),
  );
}

CatchButton _buttonOf(
  BuildContext context,
  CatchDockAction action, {
  required CatchButtonVariant variant,
  required bool waits,
  required bool fills,
}) {
  final quiet = _apart(action);
  final accent =
      variant == CatchButtonVariant.primary &&
          action.emphasis == CatchDockActionEmphasis.accent
      ? CatchRootScope.maybeOf(context)?.format ?? CatchFormat.games
      : null;
  return CatchButton(
    key: action.key,
    label: action.label,
    onPressed: action.pressedWhile(waits),
    variant: quiet ? CatchButtonVariant.quiet : variant,
    fullWidth: fills && !quiet,
    backgroundColor: accent?.accent,
    foregroundColor: action.destructive
        ? CatchTokens.of(context).danger
        : accent?.ink,
    status: action.loading ? CatchButtonStatus.loading : CatchButtonStatus.idle,
    leading: action.icon == null ? null : Icon(action.icon),
    trailing: action.opens ? CatchIcon(CatchIcons.openExternal) : null,
  );
}

/// The filled button of the main action, as wide as the row it stands in.
class CatchPrimaryActionButton extends StatelessWidget {
  const CatchPrimaryActionButton(this.action, {super.key, this.waits = false});

  final CatchDockAction action;

  /// Whether the action beside it is being done.
  final bool waits;

  @override
  Widget build(BuildContext context) => _buttonOf(
    context,
    action,
    variant: CatchButtonVariant.primary,
    waits: waits,
    fills: true,
  );
}
