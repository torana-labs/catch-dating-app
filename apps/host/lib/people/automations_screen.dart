import 'dart:async';

import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_defaults_saving.dart';
import 'package:catch_host_app/forms/form_automation_editor.dart';
import 'package:catch_host_app/people/automations_body.dart';
import 'package:catch_host_app/people/automations_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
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
/// the existing setup, and Add opens the rule editor in place.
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

  /// A new message is being set up, in this page's place.
  bool _adding = false;
  final _changing = <String, bool>{};
  final _failed = <String, Object>{};

  /// What the last save of the two built-in messages sets them to.
  EventAutoMessages? _sent;

  /// A save was tried from here: every screen that edits the event defaults
  /// shares one command, and what failed elsewhere is said there.
  bool _tried = false;

  @override
  Widget build(BuildContext context) {
    if (_adding) {
      return HostFormAutomationEditor(
        organizerId: widget.organizerId,
        onCancel: () => setState(() => _adding = false),
        onSaved: () {
          setState(() => _adding = false);
          ref
              .read(hostAutomationsReadActionsProvider)
              .refreshHostAutomations(widget.organizerId);
        },
      );
    }
    final l10n = context.l10n;
    final now = widget.now ?? ref.read(appClockProvider).now();
    final state = ref.watch(
      hostAutomationsControllerProvider(
        widget.organizerId,
        DateTime(now.year, now.month),
      ),
    );
    final defaults = ref.watch(HostEventCommands.defaultsMutation);
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-automations-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostPeopleAutomationsTitle,
          kicker: l10n.hostPeopleAutomationsKicker,
          back: CatchTopBarBack(label: l10n.hostPeopleBack),
        ),
        body: HostAutomationsBody(
          state: state,
          eventMessages: ref.watch(
            hostEventMessagesProvider(widget.organizerId),
          ),
          onEventMessages: (next) {
            if (!saveDefaults(next)) return;
            setState(() {
              _sent = next.autoMessages;
              _tried = true;
            });
          },
          onRetryUpdate: switch (retryDefaultsSave) {
            final retry? => () {
              setState(() => _tried = true);
              retry();
            },
            null => null,
          },
          saving: defaults.isPending,
          sending: defaults.isPending ? _sent : null,
          saveError: _tried ? failedMutationError(defaults) : null,
          changing: _changing,
          failed: _failed,
          onWhatsapp: () => context.pushNamed(
            Routes.hostOrganizerMessagingScreen.name,
            pathParameters: {'organizerId': widget.organizerId},
          ),
          onSwitch: (rule, enabled) => unawaited(_switch(rule, enabled)),
          onAdd: () => setState(() => _adding = true),
          onRetry: () => ref
              .read(hostAutomationsReadActionsProvider)
              .refreshHostAutomations(widget.organizerId),
        ),
      ),
    );
  }

  /// Switches [rule], and again if the host changed their mind while that
  /// saved: what they picked last is what the rule ends on, also once they
  /// left the page.
  Future<void> _switch(HostFormAutomationRule rule, bool enabled) async {
    final id = rule.ruleId;
    final saving = _changing.containsKey(id);
    setState(() {
      _changing[id] = enabled;
      _failed.remove(id);
    });
    if (saving) return;
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      var saved = rule;
      bool sent;
      do {
        final next = sent = _changing[id]!;
        // Each change is fenced by the revision the one before it left.
        saved = await HostAutomationsCommands.switchMutation.run(
          container,
          (tx) => tx
              .get(hostAutomationsCommandsProvider)
              .setEnabled(rule: saved, enabled: next),
        );
      } while (sent != _changing[id]);
      // The rule listener shows the switch; the command's rule shows until
      // the listener reaches its revision.
    } on Object catch (error) {
      if (mounted) setState(() => _failed[id] = writeFailure(error));
    } finally {
      _changing.remove(id);
      if (mounted) setState(() {});
    }
  }
}
