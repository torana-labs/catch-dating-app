import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/data/read_models/host_form_automation_reads.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'automations_controller.g.dart';

/// The organizer's automation rules and their newest page of runs across
/// every form, from the automation listeners.
@riverpod
Future<HostFormAutomationPage> hostPeopleAutomations(
  Ref ref,
  String organizerId,
) async {
  final saved = ref.watch(hostSavedAutomationRulesProvider(organizerId));
  final rules = await ref.watch(
    hostFormAutomationRulesProvider(organizerId, null).future,
  );
  final runs = await ref.watch(
    hostFormAutomationRunPagesProvider(organizerId, null).future,
  );
  return HostFormAutomationPage(
    rules: List.unmodifiable([
      for (final rule in rules)
        if (saved[rule.ruleId] case final newer?
            when newer.revision > rule.revision)
          newer
        else
          rule,
    ]),
    runs: runs.items,
    hasMore: runs.hasMore,
  );
}

/// Rules this screen just switched, shown until the rule listener reaches
/// their revision, so a switch does not flick back while the view catches
/// up with the command.
@riverpod
class HostSavedAutomationRules extends _$HostSavedAutomationRules {
  @override
  Map<String, HostFormAutomationRule> build(String organizerId) => const {};

  void record(HostFormAutomationRule rule) =>
      state = {...state, rule.ruleId: rule};
}

/// Automatic messages, composed from the WhatsApp setup read and the
/// automation rules; [month] is the first day of the month runs count in.
@riverpod
HostAutomationsState hostAutomationsController(
  Ref ref,
  String organizerId,
  DateTime month,
) {
  final setup = catchAsyncStateFromAsyncValue(
    ref.watch(hostMessagingSetupProvider(organizerId)),
  ).value;
  final whatsappOn = setup == null ? null : setup.connection?.isActive ?? false;
  final read = catchAsyncStateFromAsyncValue(
    ref.watch(hostPeopleAutomationsProvider(organizerId)),
  );
  final page = read.value;
  if (page == null) {
    return read.hasError
        ? HostAutomationsState(
            status: HostAutomationsStatus.error,
            whatsappOn: whatsappOn,
            error: read.error,
          )
        : HostAutomationsState(
            status: HostAutomationsStatus.loading,
            whatsappOn: whatsappOn,
          );
  }
  final next = DateTime(month.year, month.month + 1);
  final sent = page.runs
      .where(
        (run) =>
            run.status == HostFormAutomationRunStatus.succeeded &&
            !run.createdAt.isBefore(month) &&
            run.createdAt.isBefore(next),
      )
      .expand((run) => run.actionResults)
      .where(
        (result) =>
            result['kind'] ==
                HostFormAutomationActionKind.campaignHandoff.name &&
            result['status'] == HostFormAutomationRunStatus.succeeded.name,
      )
      .length;
  return HostAutomationsState(
    status: HostAutomationsStatus.ready,
    whatsappOn: whatsappOn,
    aroundEvents: [
      for (final rule in page.rules)
        if (hostAutomationRunsAroundEvents(rule.trigger)) rule,
    ],
    keepingPeople: [
      for (final rule in page.rules)
        if (!hostAutomationRunsAroundEvents(rule.trigger)) rule,
    ],
    sentThisMonth: sent,
    sentMore: page.hasMore,
  );
}

/// The reminder and the thanks, from the event defaults, for someone who may
/// change events.
@riverpod
HostEventMessages hostEventMessages(Ref ref, String organizerId) {
  final organizer = catchAsyncStateFromAsyncValue(
    ref.watch(watchOrganizerProvider(organizerId)),
  );
  final account = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
  if (organizer.value case final value?) {
    if (account.value case final uid?) {
      final member = ref.watch(
        organizerMemberProvider(
          OrganizerTabRequest(organizer: value, uid: uid),
        ),
      );
      if (!member.has(OrganizerPermission.events)) {
        return const HostEventMessagesHidden();
      }
      final defaults = ref.watch(
        hostEventDefaultsControllerProvider(organizerId),
      );
      if (defaults.status == HostEventDefaultsStatus.error) {
        explained(defaults.error);
      }
      return switch (defaults.status) {
        HostEventDefaultsStatus.loading => const HostEventMessagesLoading(),
        HostEventDefaultsStatus.error => const HostEventMessagesFailed(),
        HostEventDefaultsStatus.missing => const HostEventMessagesHidden(),
        HostEventDefaultsStatus.ready => switch (defaults.preferences) {
          final preferences? => HostEventMessagesReady(preferences),
          null => const HostEventMessagesHidden(),
        },
      };
    }
  }
  return organizer.isLoading || account.isLoading
      ? const HostEventMessagesLoading()
      : const HostEventMessagesFailed();
}

/// The existing automation command: turn one rule on or off, fenced by its
/// revision.
@riverpod
HostAutomationsCommands hostAutomationsCommands(Ref ref) =>
    HostAutomationsCommands(
      ref.watch(hostFormsRepositoryProvider),
      onSaved: (rule) => ref
          .read(hostSavedAutomationRulesProvider(rule.organizerId).notifier)
          .record(rule),
    );

class HostAutomationsCommands {
  const HostAutomationsCommands(this._forms, {this.onSaved});

  static final switchMutation = Mutation<HostFormAutomationRule>();

  final HostFormsRepository _forms;

  /// Receives the rule the command saved, before the listener shows it.
  final void Function(HostFormAutomationRule rule)? onSaved;

  Future<HostFormAutomationRule> setEnabled({
    required HostFormAutomationRule rule,
    required bool enabled,
  }) async {
    final saved = await _forms.setAutomationEnabled(
      organizerId: rule.organizerId,
      ruleId: rule.ruleId,
      expectedRevision: rule.revision,
      enabled: enabled,
    );
    onSaved?.call(saved);
    return saved;
  }
}

/// The commands that start this screen's reads again.
@riverpod
HostAutomationsReadActions hostAutomationsReadActions(Ref ref) =>
    HostAutomationsReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostAutomationsReadActions {
  HostAutomationsReadActions(this._ref);

  final Ref _ref;

  /// Reads Automatic messages again after a failure: the automation
  /// listeners open again, and so does the WhatsApp setup read.
  void refreshHostAutomations(String organizerId) => _ref
    ..invalidate(hostFormAutomationRulesProvider(organizerId, null))
    ..invalidate(hostFormAutomationRunPagesProvider(organizerId, null))
    ..invalidate(hostMessagingSetupProvider(organizerId))
    ..invalidate(watchOrganizerProvider(organizerId))
    ..invalidate(managerEventSetupDefaultsViewProvider(organizerId));
}
