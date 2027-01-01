part of '../event_success_activity_profile.dart';

/// When a guest-facing cue (a live prompt, a step-change nudge or a pushed
/// moment) would reach a guest's phone.
enum EventSuccessGuestCueTiming {
  /// Check-in and the first hello, as the guest arrives.
  arrival,

  /// The host moves the run of show to a new step: a new round, course or
  /// stop.
  stepChange,

  /// Anything between step changes, such as a host-initiated cue to one
  /// table.
  midStep,

  /// After the finish.
  postEvent,
}

/// Phone availability is the switch that decides whether a guest cue may
/// interrupt the guest. It never blocks something the guest opens themselves,
/// such as self check-in.
extension EventSuccessPhoneAvailabilityPolicy on EventSuccessPhoneAvailability {
  /// Whether a guest cue with [timing] may reach the guest's phone.
  ///
  /// [activityUnderway] is true while the core activity runs: the active run
  /// of show step is an activity step, or the event is between its start and
  /// end when no step is known. A planned stop is a step that is not an
  /// activity step.
  bool allowsGuestCue(
    EventSuccessGuestCueTiming timing, {
    required bool activityUnderway,
  }) {
    switch (this) {
      case EventSuccessPhoneAvailability.continuous:
        return true;
      case EventSuccessPhoneAvailability.plannedPauses:
        return timing != EventSuccessGuestCueTiming.midStep;
      case EventSuccessPhoneAvailability.arrivalAndPostEventOnly ||
          EventSuccessPhoneAvailability.hostOnlyLive ||
          EventSuccessPhoneAvailability.noneDuringActivity:
        if (timing == EventSuccessGuestCueTiming.postEvent) return true;
        if (timing == EventSuccessGuestCueTiming.midStep) return false;
        return !activityUnderway;
    }
  }
}

/// Whether [step] is part of the core activity rather than a planned pause,
/// stop, arrival or wrap.
bool eventSuccessStepIsActivity(EventRunOfShowStep? step) =>
    step?.stage == EventSuccessStage.activity;

/// When guests see a tool on their phones, for the host's setup; null when they
/// may at any time.
String? eventSuccessPhoneAvailabilityNote(
  EventSuccessPhoneAvailability phoneAvailability,
  EventSuccessDurationShape durationShape,
) {
  return switch (phoneAvailability) {
    EventSuccessPhoneAvailability.continuous => null,
    EventSuccessPhoneAvailability.plannedPauses => switch (durationShape) {
      EventSuccessDurationShape.stops =>
        'It shows on guests’ phones only between stops.',
      EventSuccessDurationShape.courses =>
        'It shows on guests’ phones only between courses.',
      EventSuccessDurationShape.continuous ||
      EventSuccessDurationShape.segments =>
        'It shows on guests’ phones only in breaks.',
      EventSuccessDurationShape.rounds =>
        'It shows on guests’ phones only between rounds.',
    },
    EventSuccessPhoneAvailability.arrivalAndPostEventOnly ||
    EventSuccessPhoneAvailability.noneDuringActivity =>
      'It shows on guests’ phones only at check-in, at planned stops and after the finish.',
    EventSuccessPhoneAvailability.hostOnlyLive =>
      'Only you use a phone during the activity. Guests see this at check-in, at planned stops and after the finish.',
  };
}

/// Modules whose content lands on guest phones during the event.
final _guestPhoneModuleIds = <String>{
  EventSuccessModuleCatalog.socialMissions.id,
  EventSuccessModuleCatalog.guidedRotations.id,
  EventSuccessModuleCatalog.liveReveal.id,
  EventSuccessModuleCatalog.wingmanRequests.id,
};
