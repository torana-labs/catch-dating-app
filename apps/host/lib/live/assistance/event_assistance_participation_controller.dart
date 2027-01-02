import 'package:catch_host_app/live/assistance/event_assistance_participation_provider.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_participation_repository.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_participation_controller.g.dart';

typedef EventParticipationEditorState =
    LiveDecisionState<
      EventParticipationSession,
      EventAssistanceParticipationChange,
      EventAssistanceParticipationResult
    >;
typedef EventParticipationForm =
    LiveDecisionForm<
      EventParticipationSession,
      EventAssistanceParticipationChange,
      EventAssistanceParticipationResult
    >;

enum EventParticipationChoice { active, temporaryBreak, departed }

/// The choice a recorded state stands for; null when nobody has marked one.
EventParticipationChoice? eventParticipationChoiceOf(
  EventAssistanceParticipation? participation,
) => switch (participation) {
  EventParticipationActive() => EventParticipationChoice.active,
  EventParticipationOnBreak() => EventParticipationChoice.temporaryBreak,
  EventParticipationDeparted() => EventParticipationChoice.departed,
  null => null,
};

extension EventParticipationDecision on EventParticipationForm {
  EventParticipationChoice? get choice =>
      eventParticipationChoiceOf(change?.participation);
  String? get returnPointId => switch (change?.participation) {
    EventParticipationOnBreak(:final resumeAtUnit) => resumeAtUnit,
    _ => null,
  };
  bool get showsReturnPoint =>
      choice == EventParticipationChoice.temporaryBreak &&
      review.view.returnPoints.isNotEmpty;
}

/// One guest owns one pending participation decision across review refresh and
/// closure.
@riverpod
class EventAssistanceParticipationEditor
    extends _$EventAssistanceParticipationEditor
    with LiveDecisions {
  @override
  EventParticipationEditorState build(EventAssistanceGuestScope scope) =>
      start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: participationSessionChanged,
    other: 'Choose the reviewed guest.',
    stale: 'Reload the current guest participation.',
    nothingChosen: 'Review a participation decision before continuing.',
    nothingToRetry: 'There is no participation decision to retry.',
  );

  @override
  bool belongs(EventParticipationSession review) => review.view.scope == scope;

  @override
  ProviderBase<AsyncValue<Object?>> readOf(EventParticipationSession review) =>
      eventAssistanceParticipationReviewProvider(scope);

  void open(EventParticipationSession review) => openReview(review);

  @override
  Future<EventAssistanceParticipationResult> send(
    EventAssistanceParticipationChange change,
  ) => ref.read(eventAssistanceParticipationRepositoryProvider).apply(change);

  @override
  void checkResult(
    EventParticipationSession review,
    EventAssistanceParticipationChange change,
    EventAssistanceParticipationResult result,
  ) => result.requireChange(change);

  @override
  void refreshReview(EventParticipationSession review) =>
      ref.read(cacheTagsProvider).invalidate({EventBreaksTag(scope.eventId)});

  @override
  void afterSave(
    EventParticipationSession review,
    EventAssistanceParticipationChange change,
  ) => refreshReview(review);

  @override
  void afterRefusal(
    EventParticipationSession review,
    EventAssistanceParticipationChange change,
  ) => refreshReview(review);

  void select(EventParticipationChoice choice) => _stage(switch (choice) {
    EventParticipationChoice.active =>
      const EventAssistanceParticipation.active(),
    EventParticipationChoice.departed =>
      const EventAssistanceParticipation.departed(),
    EventParticipationChoice.temporaryBreak =>
      EventAssistanceParticipation.onBreak(
        resumeAtUnit: state.form?.returnPointId,
      ),
  });

  void selectReturnPoint(String? unitId) {
    final form = state.form;
    if (form == null || !form.canSelect) return;
    if (form.choice != EventParticipationChoice.temporaryBreak ||
        (unitId != null &&
            !form.review.view.returnPoints.any((p) => p.unitId == unitId))) {
      throw ArgumentError('Choose a return point from this event snapshot.');
    }
    _stage(EventAssistanceParticipation.onBreak(resumeAtUnit: unitId));
  }

  void _stage(EventAssistanceParticipation participation) => stage(
    (review) => review.view.prepareChange(
      operationId: newLiveWriteId('participation:'),
      participation: participation,
    ),
  );
}
