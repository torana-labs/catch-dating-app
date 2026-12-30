import 'dart:async';

import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_defaults_saving.dart';
import 'package:catch_host_app/people/automations_body.dart';
import 'package:catch_host_app/people/automations_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Automatic messages: the reminder and thanks around each event, the
/// organizer's automation rules, and the WhatsApp number they use.
///
/// It watches [hostAutomationsControllerProvider]; a switch runs the
/// existing turn-on-or-off command, the two built-in messages save with the
/// event defaults through [HostEventDefaultsSaving], the WhatsApp row opens
/// the existing setup, and Add opens the compose screen.
class HostAutomationsScreen extends ConsumerStatefulWidget {
  const HostAutomationsScreen({
    super.key,
    required this.organizerId,
    this.now,
    this.journal = const ManagerEventSetupDefaultsJournal(),
  });

  final String organizerId;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  /// Where an unconfirmed defaults save waits; replaced in tests.
  final ManagerEventSetupDefaultsJournal journal;

  @override
  ConsumerState<HostAutomationsScreen> createState() =>
      _HostAutomationsScreenState();
}

class _HostAutomationsScreenState extends ConsumerState<HostAutomationsScreen>
    with HostEventDefaultsSaving {
  @override
  String get defaultsOrganizerId => widget.organizerId;

  @override
  ManagerEventSetupDefaultsJournal get defaultsJournal => widget.journal;

  final Set<String> _changing = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = widget.now ?? ref.read(appClockProvider).now();
    final state = ref.watch(
      hostAutomationsControllerProvider(
        widget.organizerId,
        DateTime(now.year, now.month),
      ),
    );
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostAutomationsCommands.switchMutation,
        HostEventCommands.defaultsMutation,
      ],
      errorContext: AppErrorContext.organizer,
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-automations-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostPeopleAutomationsTitle,
          kicker: l10n.hostPeopleAutomationsKicker,
          back: CatchTopBarBack(
            label: l10n.hostPeopleBack,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        body: HostAutomationsBody(
          state: state,
          eventMessages: ref.watch(
            hostEventMessagesProvider(widget.organizerId),
          ),
          onEventMessages: saveDefaults,
          onRetryUpdate: retryDefaultsSave,
          saving: ref.watch(HostEventCommands.defaultsMutation).isPending,
          changing: _changing,
          onWhatsapp: () => context.pushNamed(
            Routes.hostOrganizerMessagingScreen.name,
            pathParameters: {'organizerId': widget.organizerId},
          ),
          onSwitch: (rule, enabled) => unawaited(_switch(rule, enabled)),
          onAdd: () => context.pushNamed(
            Routes.hostNewMessageScreen.name,
            queryParameters: {'organizerId': widget.organizerId},
          ),
          onRetry: () => ref
              .read(hostAutomationsReadActionsProvider)
              .refreshHostAutomations(widget.organizerId),
        ),
      ),
    );
  }

  Future<void> _switch(HostFormAutomationRule rule, bool enabled) async {
    setState(() => _changing.add(rule.ruleId));
    try {
      await HostAutomationsCommands.switchMutation.run(
        ref,
        (tx) => tx
            .get(hostAutomationsCommandsProvider)
            .setEnabled(rule: rule, enabled: enabled),
      );
      // The rule listener shows the switch; the command's rule shows until
      // the listener reaches its revision.
    } on Object {
      // The mutation is watched for errors, which the screen shows.
    } finally {
      if (mounted) setState(() => _changing.remove(rule.ruleId));
    }
  }
}
