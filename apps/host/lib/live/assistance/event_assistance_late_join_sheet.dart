import 'package:catch_host_app/live/assistance/event_assistance_late_join_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_setting_editor.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_setting_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_late_join_draft.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceLateJoinSheet extends ConsumerWidget {
  const EventAssistanceLateJoinSheet({
    super.key,
    required this.scope,
    required this.groupLabel,
  });
  final EventAssistanceGroupScope scope;
  final String groupLabel;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageProvider = eventAssistanceLateJoinSettingProvider(scope);
    final page = ref.watch(pageProvider);
    final pageState = catchAsyncStateFromAsyncValue(page);
    final owner = eventAssistanceLateJoinSettingEditorProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is LateJoinSettingForm ? state : null;
    final privateReadDenied =
        pageState.error is PermissionException ||
        pageState.error is SignInRequiredException ||
        pageState.error is AppException &&
            {
              'permission-denied',
              'unauthenticated',
              'sign-in-required',
            }.contains((pageState.error! as AppException).code);
    void reload() {
      if (form?.canReload ?? false) {
        controller.reload();
      } else {
        ref.read(pageProvider.notifier).reload();
      }
    }

    return EventAssistanceReviewSheet<LateJoinSettingSession>(
      title: context.l10n.eventAssistanceLateJoinTitle,
      value: form == null || privateReadDenied ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: state is LateJoinSettingFormUnavailable ? state.error : null,
      onReload: reload,
      builder: (context, session, run, failure) {
        final fresh = pageState.isSettledData ? pageState.value : null;
        final base = form?.result?.view ?? session.view;
        final view =
            fresh != null &&
                fresh.view.serverTime >= base.serverTime &&
                fresh.view.ownRevision >= base.ownRevision
            ? fresh.view
            : base;
        final initial = LateJoinSettingDraft.fromView(view);
        return EventAssistanceLateJoinForm(
          key: ObjectKey(fresh ?? session),
          initialDraft: initial,
          groupId: scope.groupId,
          groupLabel: groupLabel,
          setup: view.setup,
          serverTime: view.serverTime,
          status: view.status,
          origin: view.origin,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            session.isCurrent,
          ),
          suggestedRules: view.suggested?.rules,
          submittedDraft: form?.change == null
              ? null
              : LateJoinSettingDraft.fromPreference(
                  form!.change!.preference,
                  fallbackRules: initial.rules,
                ),
          error: pageState.error ?? form?.error ?? failure,
          onSave: (draft) => run(() {
            final review = fresh ?? session;
            controller.open(review);
            controller.select(draft.preferenceFor(review.view));
            return controller.submit();
          }),
          onRetry: () => run(controller.retry),
          onReload: reload,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
