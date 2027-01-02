import 'package:catch_host_app/live/assistance/event_assistance_late_join_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_settings_controller.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_runtime_form.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_late_join_draft.dart';
import 'package:catch_live/domain/event_assistance_late_join_setting.dart';
import 'package:catch_live/domain/event_rehearsal_settings_change.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The retained owner decides which form is shown while a save is unresolved.
class EventRehearsalSettingsSheet extends ConsumerWidget {
  const EventRehearsalSettingsSheet({
    super.key,
    required this.sessionId,
    this.groupId,
  });
  final String sessionId;
  final String? groupId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventRehearsalAssistanceProvider(sessionId);
    final page = ref.watch(query);
    final pageState = catchAsyncStateFromAsyncValue(page);
    final owner = eventRehearsalSettingsControllerProvider(sessionId);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is RehearsalSettingsForm ? state : null;
    final target = form == null ? groupId : form.groupId;
    final denied =
        pageState.error is AppException &&
        {
          'permission-denied',
          'unauthenticated',
          'sign-in-required',
          'session-changed',
        }.contains((pageState.error! as AppException).code);
    void reload() {
      if (form?.canReload ?? false) {
        controller.reload();
      } else if (form == null) {
        ref.read(query.notifier).reload();
      }
    }

    void done() {
      controller.close();
      Navigator.of(context).pop();
    }

    final title = target == null
        ? context.l10n.eventAssistanceRuntimeTitle
        : context.l10n.eventAssistanceLateJoinTitle;
    return EventAssistanceReviewSheet<RehearsalAssistanceReview>(
      title: title,
      value: form == null || denied ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: state is RehearsalSettingsUnavailable ? state.error : null,
      onReload: reload,
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final fresh = pageState.isSettledData ? pageState.value : null;
        final base = form?.result ?? review.snapshot;
        final snapshot =
            form?.phase == EventAssistancePhase.saved &&
                fresh != null &&
                fresh.snapshot.session.runtimeRevision >=
                    base.session.runtimeRevision
            ? fresh.snapshot
            : base;
        final settings = snapshot.settingsReview;
        if (settings == null ||
            target != null && !settings.groups.containsKey(target)) {
          return EventAssistanceMissingSheet(
            title: title,
            message: l10n.hostEventRehearsalStaffReadOnly,
            onReload: reload,
          );
        }
        final phase = (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
          form != null || review.isCurrent,
        );
        final error = pageState.error ?? form?.error ?? failure;
        void save(RehearsalSettingsDecision decision) => run(() {
          controller.open(fresh ?? review, groupId: target);
          controller.select(decision);
          return controller.submit();
        });
        if (target == null) {
          return EventRehearsalRuntimeForm(
            key: ObjectKey(form?.review ?? review),
            snapshot: snapshot,
            phase: phase,
            submitted: form?.change?.decision,
            error: error,
            onConfigure: (value) => save(RehearsalConfigureUpdates(value)),
            onPause: () => save(const RehearsalPauseUpdates()),
            onRetry: () => run(controller.retry),
            onReload: reload,
            onDone: done,
          );
        }
        final group = settings.groups[target]!;
        final rules = group.effective?.rules ?? settings.suggested.rules;
        return EventAssistanceLateJoinForm(
          key: ObjectKey(form?.review ?? review),
          initialDraft: LateJoinSettingDraft.fromPreference(
            target == 'event:whole' && group.preference is LateJoinInherit
                ? LateJoinConfigured(settings.suggested)
                : group.preference,
            fallbackRules: rules,
          ),
          groupId: target,
          groupLabel: group.label,
          setup: group.setup,
          serverTime: settings.serverTime,
          runtimeTiming: settings.runtimeTiming,
          status: group.status,
          origin: group.origin,
          phase: phase,
          readOnly: settings.canConfigure
              ? null
              : l10n.eventAssistanceRuntimeClosed,
          suggestedRules: settings.suggested.rules,
          submittedDraft: switch (form?.change?.decision) {
            RehearsalSetRule(:final preference) =>
              LateJoinSettingDraft.fromPreference(
                preference,
                fallbackRules: rules,
              ),
            _ => null,
          },
          error: error,
          onSave: (draft) => run(() {
            final current = fresh ?? review;
            controller.open(current, groupId: target);
            final currentSettings = current.snapshot.settingsReview!;
            controller.select(
              RehearsalSetRule(
                target,
                draft.preferenceForSetup(
                  groupId: target,
                  serverTime: currentSettings.serverTime,
                  setup: currentSettings.groups[target]?.setup,
                  runtimeTiming: currentSettings.runtimeTiming,
                ),
              ),
            );
            return controller.submit();
          }),
          onRetry: () => run(controller.retry),
          onReload: reload,
          onDone: done,
        );
      },
    );
  }
}
