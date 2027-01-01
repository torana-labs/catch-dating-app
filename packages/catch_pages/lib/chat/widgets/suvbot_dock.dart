import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/suvbot_action_item.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef SuvbotActionCallback = Future<void> Function(SuvbotActionItem action);
typedef SuvbotTextActionCallback =
    Future<void> Function(SuvbotActionItem action, String text);

/// Suvbot's demo controls, docked under its chat: check and refresh the
/// demo, seed a test state, pair a tester by phone, and reset. One runs at a
/// time. Public for Widgetbook.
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
  /// The control pressed last: while it runs, only its button changes.
  String? _pressed;

  void _run(SuvbotActionItem action, VoidCallback start) {
    if (widget.pending) return;
    setState(() => _pressed = action.id);
    start();
  }

  CatchButtonStatus _status(Iterable<SuvbotActionItem> actions) =>
      widget.pending && actions.any((action) => action.id == _pressed)
      ? CatchButtonStatus.loading
      : CatchButtonStatus.idle;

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
          final items = widget.actions.value ?? const <SuvbotActionItem>[];
          final byId = {for (final action in items) action.id: action};
          final warmActions = [
            byId[l10n.chatsSuvbotActionBarVisiblecopyWarmsignupstate],
            byId[l10n.chatsSuvbotActionBarVisiblecopyWarmposteventstate],
            byId[l10n.chatsSuvbotActionBarVisiblecopyWarmchatstate],
            byId[l10n.chatsSuvbotActionBarVisiblecopyWarmpaymentstate],
          ].whereType<SuvbotActionItem>().toList(growable: false);
          final resetActions = [
            byId[l10n.chatsSuvbotActionBarVisiblecopyResetchats],
            byId[l10n.chatsSuvbotActionBarVisiblecopyResetbookings],
            byId[l10n.chatsSuvbotActionBarVisiblecopyResetnotifications],
            byId[l10n.chatsSuvbotActionBarVisiblecopyCleardemostate],
          ].whereType<SuvbotActionItem>().toList(growable: false);
          final checkAction =
              byId[l10n.chatsSuvbotActionBarVisiblecopyCheckdemostate];
          final refreshAction =
              byId[l10n.chatsSuvbotActionBarVisiblecopyRefreshdemostate];
          final helpAction = byId[l10n.chatsSuvbotActionBarVisiblecopyHelp];
          final matchAction =
              byId[l10n.chatsSuvbotActionBarVisiblecopyMatchtesterbyphone];

          return CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchStack(
                gap: CatchStackGap.g2,
                children: [
                  CatchText(
                    l10n.chatsSuvbotActionBarTextSuvbotControls,
                    variant: CatchTextVariant.titleRow,
                  ),
                  CatchText(
                    l10n.chatsSuvbotActionBarTextNoTypingNeeded,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
                ],
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                equal: true,
                children: [
                  if (checkAction != null)
                    CatchButton(
                      label: checkAction.label,
                      onPressed: () => _run(
                        checkAction,
                        () => unawaited(widget.onAction(checkAction)),
                      ),
                      variant: CatchButtonVariant.secondary,
                      size: CatchButtonSize.md,
                      fullWidth: true,
                      status: _status([checkAction]),
                      leading: CatchIcon(_iconFor(checkAction.icon)),
                    ),
                  if (refreshAction != null)
                    CatchButton(
                      label: l10n.chatsSuvbotActionBarLabelRefreshAll,
                      onPressed: () => _run(
                        refreshAction,
                        () => unawaited(widget.onAction(refreshAction)),
                      ),
                      variant: CatchButtonVariant.danger,
                      size: CatchButtonSize.md,
                      fullWidth: true,
                      status: _status([refreshAction]),
                      leading: CatchIcon(_iconFor(refreshAction.icon)),
                    ),
                ],
              ),
              if (warmActions.isNotEmpty) ...[
                CatchText(
                  l10n.chatsSuvbotActionBarTextCreateATestState,
                  variant: CatchTextVariant.labelKicker,
                  tone: CatchTextTone.secondary,
                ),
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g6,
                  wrap: true,
                  children: [
                    for (final action in warmActions)
                      CatchButton(
                        label: _shortWarmLabel(action),
                        status: _status([action]),
                        onPressed: () => _run(
                          action,
                          () => unawaited(widget.onAction(action)),
                        ),
                        variant: CatchButtonVariant.secondary,
                        size: CatchButtonSize.sm,
                        leading: CatchIcon(
                          _iconFor(action.icon),
                          size: CatchIconSize.xs,
                        ),
                      ),
                  ],
                ),
              ],
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                equal: true,
                children: [
                  if (matchAction != null)
                    CatchButton(
                      label: matchAction.label,
                      onPressed: () {
                        if (widget.pending) return;
                        _showMatchTesterSheet(
                          context,
                          action: matchAction,
                          onTextAction: (action, text) async => _run(
                            action,
                            () => unawaited(widget.onTextAction(action, text)),
                          ),
                        );
                      },
                      variant: CatchButtonVariant.secondary,
                      size: CatchButtonSize.md,
                      fullWidth: true,
                      status: _status([matchAction]),
                      leading: CatchIcon(_iconFor(matchAction.icon)),
                    ),
                  if (resetActions.isNotEmpty)
                    CatchButton(
                      label: l10n.chatsSuvbotActionBarLabelReset,
                      onPressed: () {
                        if (widget.pending) return;
                        _showResetSheet(
                          context,
                          actions: resetActions,
                          onAction: (action) async => _run(
                            action,
                            () => unawaited(widget.onAction(action)),
                          ),
                        );
                      },
                      variant: CatchButtonVariant.danger,
                      size: CatchButtonSize.md,
                      fullWidth: true,
                      status: _status(resetActions),
                      leading: CatchIcon(CatchIcons.cleanup),
                    ),
                ],
              ),
              if (helpAction != null)
                CatchButton(
                  label: helpAction.label,
                  onPressed: () => _run(
                    helpAction,
                    () => unawaited(widget.onAction(helpAction)),
                  ),
                  variant: CatchButtonVariant.quiet,
                  size: CatchButtonSize.sm,
                  leading: CatchIcon(CatchIcons.help, size: CatchIconSize.xs),
                ),
            ],
          );
        }(),
        CatchAsyncStatus.loading => const CatchLoadingIndicator(),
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

Future<void> _showResetSheet(
  BuildContext context, {
  required List<SuvbotActionItem> actions,
  required SuvbotActionCallback onAction,
}) {
  return showCatchBottomSheet<void>(
    context: context,
    builder: (context) => CatchSheet.sections(
      [
        CatchSection(
          children: [
            for (final action in actions)
              SuvbotResetActionRow(
                action: action,
                onTap: () {
                  Navigator.of(context).pop();
                  unawaited(onAction(action));
                },
              ),
          ],
        ),
      ],
      title: context.l10n.chatsSuvbotActionBarTitleResetDemoState,
      subtitle: context.l10n.chatsSuvbotActionBarSubtitleTheseActionsOnlyTouch,
    ),
  );
}

/// One reset in the reset sheet: what it clears and why, in the danger tone
/// when it cannot be undone. Public for Widgetbook.
class SuvbotResetActionRow extends StatelessWidget {
  const SuvbotResetActionRow({
    super.key,
    required this.action,
    required this.onTap,
  });

  final SuvbotActionItem action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CatchLinkRow(
    icon: _iconFor(action.icon),
    title: action.label,
    support: action.description,
    destructive: action.destructive,
    onTap: onTap,
  );
}

Future<void> _showMatchTesterSheet(
  BuildContext context, {
  required SuvbotActionItem action,
  required SuvbotTextActionCallback onTextAction,
}) {
  return showCatchBottomSheet<void>(
    context: context,
    builder: (context) =>
        MatchTesterSheet(action: action, onTextAction: onTextAction),
  );
}

/// Pairs the signed-in tester with an allowlisted beta tester by phone.
/// Public for Widgetbook.
class MatchTesterSheet extends StatefulWidget {
  const MatchTesterSheet({
    super.key,
    required this.action,
    required this.onTextAction,
  });

  final SuvbotActionItem action;
  final SuvbotTextActionCallback onTextAction;

  @override
  State<MatchTesterSheet> createState() => _MatchTesterSheetState();
}

class _MatchTesterSheetState extends State<MatchTesterSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchFieldLanes.single(
          child: CatchField.input(
            copy: catchFieldCopy(l10n),
            title: l10n.chatsSuvbotActionBarTitlePhoneNumber,
            contract:
                CatchContractConstraints.mobileFormStateSuvbotTesterPhoneNumber,
            controller: _controller,
            keyboardType: TextInputType.phone,
            autofocus: true,
            placeholder: '+919999999999',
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
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop();
    unawaited(widget.onTextAction(widget.action, value));
  }
}

String _shortWarmLabel(SuvbotActionItem action) => switch (action.id) {
  'warmSignupState' => 'Signups',
  'warmPostEventState' => 'Post-event',
  'warmChatState' => 'Chats',
  'warmPaymentState' => 'Payments',
  _ => action.label,
};

IconData _iconFor(String icon) => switch (icon) {
  'refresh' => CatchIcons.refresh,
  'clean' => CatchIcons.cleanup,
  'event' => CatchIcons.eventConfirmed,
  'flag' => CatchIcons.flag,
  'chat' => CatchIcons.conversations,
  'payment' => CatchIcons.payment,
  'chatReset' => CatchIcons.conversations,
  'eventReset' => CatchIcons.eventUnavailable,
  'notifications' => CatchIcons.notificationsOff,
  'personAdd' => CatchIcons.addPerson,
  'check' => CatchIcons.review,
  'help' => CatchIcons.help,
  _ => CatchIcons.magic,
};
