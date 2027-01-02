import 'dart:async';
import 'dart:math';

import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_editor.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_departure_draft.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceDepartureSheet extends ConsumerWidget {
  const EventAssistanceDepartureSheet({
    super.key,
    required this.scope,
    required this.eventEnd,
    required this.groupLabel,
    this.staffGuests,
  });
  final EventAssistanceGroupScope scope;
  final DateTime eventEnd;
  final String groupLabel;

  /// The group's checked-in guests when its own staff open the sheet; they
  /// cannot read the event's guest list. Null for a manager.
  final List<({String id, String name})>? staffGuests;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventAssistanceDepartureProvider(scope);
    final page = ref.watch(query);
    final owner = eventAssistanceDepartureEditorProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is EventDepartureForm ? state : null;
    final attendees = staffGuests == null
        ? ref.watch(watchEventAttendeesProvider(scope.eventId))
        : const AsyncData(<EventAttendee>[]);
    final attendeesState = catchAsyncStateFromAsyncValue(attendees);
    final routeChange = ref.watch(
      EventAssistanceDepartureController.routeMutation(scope),
    );
    final routeError = routeChange.hasError
        ? (routeChange as MutationError).error
        : null;
    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
      if (staffGuests == null) {
        ref.invalidate(watchEventAttendeesProvider(scope.eventId));
      }
    }

    Future<void> changeRoute(
      EventDepartureSession review,
      String alternativeId,
    ) async {
      try {
        await EventAssistanceDepartureController.routeMutation(scope).run(ref, (
          tx,
        ) {
          final departure = tx.get(
            eventAssistanceDepartureControllerProvider.notifier,
          );
          return departure.changeRoute(
            review,
            departure.prepareRouteChange(
              session: review,
              alternativeId: alternativeId,
            ),
          );
        });
      } on Object {
        // The sheet shows why, under the button, from routeError.
        return;
      }
      if (context.mounted) {
        showCatchNotice(context, context.l10n.eventAssistanceRouteChangeSaved);
      }
    }

    return EventAssistanceReviewSheet<EventDepartureSession>(
      title: context.l10n.eventAssistanceDepartureTitle,
      value: form == null ? page : AsyncData(form.session),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        EventDepartureFormUnavailable(:final error) => error,
        EventDepartureFormIdle() || EventDepartureForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final view = form?.result?.view ?? review.view;
        final progress = view.progress;
        return EventAssistanceDepartureForm(
          key: ObjectKey(review),
          groupLabel: groupLabel,
          destinations: [
            for (final d in review.view.destinations)
              (
                target: d.target,
                label: d.label,
                detail: [
                  if (d.location.name != d.label) d.location.name,
                  d.location.address,
                  d.location.notes,
                ].whereType<String>().where((s) => s.isNotEmpty).join('\n'),
              ),
          ],
          currentDestination: progress == null
              ? null
              : view.destinations
                        .where((d) => d.target == progress.destination)
                        .firstOrNull
                        ?.label ??
                    context.l10n.eventAssistanceDepartureSourceChanged,
          sourceChanged:
              view.freshness == AssistanceProgressFreshness.sourceChanged,
          guests:
              staffGuests ??
              [
                for (final a in attendeesState.value ?? const <EventAttendee>[])
                  if (a.isCheckedIn) (id: a.id, name: a.displayName),
              ],
          rosterLoading:
              attendeesState.isLoading ||
              attendeesState.isRefreshing ||
              attendeesState.retrying,
          rosterError: attendeesState.error,
          canConfirm: review.view.canConfirm,
          actorUid: review.account.uid,
          serverTime: review.view.serverTime,
          checkpointUntil: min(
            review.view.authority.validUntil - 1,
            min(
              review.view.serverTime + 604800000,
              eventEnd.millisecondsSinceEpoch + 14400000,
            ),
          ),
          phase: switch (form?.phase) {
            null ||
            EventDepartureFormPhase.choosing => EventAssistancePhase.ready,
            EventDepartureFormPhase.reviewingRoster ||
            EventDepartureFormPhase.submitting =>
              EventAssistancePhase.submitting,
            EventDepartureFormPhase.retryRequired =>
              EventAssistancePhase.retryRequired,
            EventDepartureFormPhase.refreshRequired =>
              EventAssistancePhase.refreshRequired,
            EventDepartureFormPhase.saved => EventAssistancePhase.saved,
          }.whenCurrent(review.isCurrent),
          submittedDraft: form?.destination == null
              ? null
              : EventAssistanceDepartureDraft(
                  destination: form!.destination!,
                  roster: form.selection,
                  checkpoint: form.checkpoint,
                ),
          error: form?.error ?? failure,
          routeChoices: [
            if (review.view.canChangeRoute)
              for (final d in review.view.destinations)
                if (d.target != review.view.progress!.destination)
                  (alternativeId: d.alternativeId, label: d.label),
          ],
          routeChanging: routeChange.isPending,
          routeError: routeError,
          onChangeRoute: form != null || !review.isCurrent
              ? null
              : (alternativeId) =>
                    unawaited(changeRoute(review, alternativeId)),
          onConfirm: (draft) => run(() async {
            controller.open(review);
            controller.selectDestination(draft.destination);
            controller.selectRoster(draft.roster?.attendeeIds);
            if (draft.roster != null) await controller.reviewRoster();
            controller.setCheckpoint(draft.checkpoint);
            return controller.submit();
          }),
          onRetry: () => run(controller.submit),
          onReload: reload,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
