import 'dart:async';

import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/suvbot_action_item.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef SuvbotActionCallback = Future<void> Function(SuvbotActionItem action);
typedef SuvbotTextActionCallback =
    Future<void> Function(SuvbotActionItem action, String text);

/// Suvbot's demo controls, docked under its chat: one checks the demo, the
/// other opens the rest. The server names them; one runs at a time. Public for
/// Widgetbook.
class SuvbotDock extends StatefulWidget {
  const SuvbotDock({
    super.key,
    required this.actions,
    required this.pending,
    required this.onAction,
    required this.onTextAction,
    required this.onRetry,
    this.error,
  });

  final CatchAsyncState<List<SuvbotActionItem>> actions;
  final bool pending;
  final SuvbotActionCallback onAction;
  final SuvbotTextActionCallback onTextAction;
  final VoidCallback onRetry;

  /// Why the last action did not go through.
  final Object? error;

  @override
  State<SuvbotDock> createState() => _SuvbotDockState();
}

class _SuvbotDockState extends State<SuvbotDock> {
  static const _check = 'checkDemoState';
  static const _matchTester = 'matchTesterByPhone';

  /// The control pressed last: while it runs, only its button changes.
  String? _pressed;

  void _run(SuvbotActionItem action, {String? text}) {
    if (widget.pending) return;
    setState(() => _pressed = action.id);
    unawaited(
      text == null
          ? widget.onAction(action)
          : widget.onTextAction(action, text),
    );
  }

  Future<void> _open(List<SuvbotActionItem> actions) async {
    if (widget.pending) return;
    final action = await showCatchBottomSheet<SuvbotActionItem>(
      context: context,
      builder: (_) => SuvbotActionsSheet(actions: actions),
    );
    if (!mounted || action == null) return;
    if (action.id != _matchTester) return _run(action);
    final phone = await showCatchBottomSheet<String>(
      context: context,
      builder: (_) => const MatchTesterSheet(),
    );
    if (mounted && phone != null) _run(action, text: phone);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDock.custom(
      header: switch (widget.error) {
        final error? => CatchLocalizedErrorBanner(
          error,
          context: AppErrorContext.chat,
        ),
        null => null,
      },
      child: switch (widget.actions.status) {
        CatchAsyncStatus.data => () {
          // Besides the tester's number, nothing here takes words.
          final actions = [
            for (final action
                in widget.actions.value ?? const <SuvbotActionItem>[])
              if (!action.requiresText || action.id == _matchTester) action,
          ];
          final check = actions.where((action) => action.id == _check);
          return CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              for (final action in check)
                CatchButton(
                  label: action.label,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  status: widget.pending && _pressed == _check
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () => _run(action),
                ),
              if (actions.length > check.length)
                CatchButton(
                  label: l10n.chatsSuvbotActionBarTextSuvbotControls,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  status:
                      widget.pending && _pressed != null && _pressed != _check
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () => unawaited(
                    _open([
                      for (final action in actions)
                        if (action.id != _check) action,
                    ]),
                  ),
                ),
            ],
          );
        }(),
        // The one control every list has, already on its way.
        CatchAsyncStatus.loading => CatchButton(
          label: l10n.chatsSuvbotActionBarTextSuvbotControls,
          variant: CatchButtonVariant.secondary,
          fullWidth: true,
          status: CatchButtonStatus.loading,
          onPressed: () {},
        ),
        CatchAsyncStatus.error => CatchLocalizedErrorBanner(
          widget.actions.error!,
          title: l10n.chatsSuvbotControlsFailed,
          context: AppErrorContext.chat,
          onRetry: widget.onRetry,
        ),
      },
    );
  }
}

/// Every demo control with what it does, the ones that can't be undone apart.
/// It closes with the one that was picked. Public for Widgetbook.
class SuvbotActionsSheet extends StatelessWidget {
  const SuvbotActionsSheet({super.key, required this.actions});

  final List<SuvbotActionItem> actions;

  @override
  Widget build(BuildContext context) => CatchSheet.sections(
    [
      for (final destructive in const [false, true])
        if (actions.any((action) => action.destructive == destructive))
          CatchSection(
            title: destructive
                ? context.l10n.chatsSuvbotActionBarTitleResetDemoState
                : null,
            children: [
              for (final action in actions)
                if (action.destructive == destructive)
                  CatchLinkRow(
                    title: action.label,
                    support: action.description,
                    destructive: destructive,
                    onTap: () => Navigator.of(context).pop(action),
                  ),
            ],
          ),
    ],
    title: context.l10n.chatsSuvbotActionBarTextSuvbotControls,
    subtitle: context.l10n.chatsSuvbotActionBarSubtitleTheseActionsOnlyTouch,
  );
}

/// Asks for the phone number of an allowlisted beta tester, and closes with it.
/// Public for Widgetbook.
class MatchTesterSheet extends StatefulWidget {
  const MatchTesterSheet({super.key});

  @override
  State<MatchTesterSheet> createState() => _MatchTesterSheetState();
}

class _MatchTesterSheetState extends State<MatchTesterSheet> {
  PhoneParts _phone = (dialCode: defaultCountryMarket.dialCode, number: '');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchFormScope(
          limits: _phoneLimits,
          child: PhoneNumberField(
            field: _TesterField.phone,
            label: l10n.chatsSuvbotActionBarTitlePhoneNumber,
            value: _phone,
            autofocus: true,
            onChanged: (phone) => setState(() => _phone = phone),
          ),
        ),
      ],
      title: l10n.chatsSuvbotActionBarTextMatchTester,
      subtitle: l10n.chatsSuvbotActionBarTextEnterAnAllowlistedBeta,
      primary: CatchDockAction(
        label: l10n.chatsSuvbotActionBarLabelCreateMatch,
        icon: CatchIcons.addPerson,
        onPressed: _submit,
      ),
    );
  }

  void _submit() {
    final (:dialCode, :number) = _phone;
    if (number.isEmpty) return;
    // A whole number pasted in brings its country along.
    final whole = number.length > 10 && '+$number'.startsWith(dialCode);
    Navigator.of(context).pop(whole ? '+$number' : '$dialCode$number');
  }
}

enum _TesterField { phone }

final _phoneLimits = <_TesterField, CatchFieldLimits>{
  _TesterField.phone:
      CatchContractConstraints.mobileFormStateSuvbotTesterPhoneNumber.limits,
};
