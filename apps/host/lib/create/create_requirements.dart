import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_l10n/l10n.dart';

// What an event needs, in one place. A name, a format, a date and a start are
// enough to save one. Guests need more before it is published: where it is,
// how far and how fast a run goes, and a price or the page that sells the
// tickets. Photos, the description, guest information, who can come, the
// repeat and the plan are all extra.

/// What guests still need before [state]'s event can be published, in the
/// order of the steps. The form answers for its own fields, which may be
/// newer than the server's list; the server adds what no field here holds.
List<CreateProblem> createNeeds(CreateFlowState state) {
  final draft = state.draft;
  final run = state.format == CreateFormat.run;
  final distance = double.tryParse(draft.distance ?? '');
  final placed =
      (draft.meetingPoint ?? '').trim().isNotEmpty &&
      draft.startingPointLat != null &&
      draft.startingPointLng != null;
  return [
    if ((draft.name ?? '').trim().isEmpty) CreateProblem.name,
    if (state.format == null) CreateProblem.format,
    if (run &&
        (distance == null ||
            distance <= 0 ||
            distance > createFieldLimits[CreateField.distance]!.max!))
      CreateProblem.distance,
    if (run && draft.paceName == null) CreateProblem.pace,
    if (draft.eventLocalDate == null) CreateProblem.date,
    if (draft.eventLocalStartTime == null) CreateProblem.start,
    if (!placed) CreateProblem.place,
    ?createTicketsProblem(state),
    if (state.eventId != null)
      for (final item in state.stillToSet)
        ?switch (item) {
          'futureActive' => CreateProblem.schedule,
          'organizerVisibility' => CreateProblem.organizer,
          'duration' ||
          'venue' ||
          'format' ||
          'admissionTerms' ||
          'distancePace' => null,
          _ => CreateProblem.review,
        },
  ];
}

/// What the tickets step cannot be saved without: a price, or a whole link to
/// the page that sells them.
CreateProblem? createTicketsProblem(CreateFlowState state) {
  final draft = state.draft;
  if (draft.externalBookingMode) {
    final url = (draft.externalEventUrl ?? '').trim();
    return PrivateEventExternalBooking.forUrl(url).isValid
        ? null
        : CreateProblem.bookingLink;
  }
  final currency = createCurrencyOf(state);
  return createPriceProblem(
    createPriceMinor(draft.price, currencyCode: currency),
  );
}

/// What is wrong with a price of [minor], in its currency's smallest coin.
CreateProblem? createPriceProblem(int? minor) => minor == null
    ? CreateProblem.price
    : minor > createHighestPriceMinor
    ? CreateProblem.priceTooHigh
    : null;

/// [need] as the thing to do about it.
String createNeedLabel(AppLocalizations l10n, CreateProblem need) =>
    switch (need) {
      CreateProblem.name => l10n.hostCreateNameNeeded,
      CreateProblem.format => l10n.hostCreateFormatNeeded,
      CreateProblem.distance => l10n.hostCreateDistanceNeeded,
      CreateProblem.pace => l10n.hostCreatePaceNeeded,
      CreateProblem.date => l10n.hostCreateDateNeeded,
      CreateProblem.start => l10n.hostCreateStartNeeded,
      CreateProblem.place => l10n.hostCreatePlaceNeeded,
      CreateProblem.price => l10n.hostCreatePriceNeeded,
      CreateProblem.priceTooHigh => l10n.hostCreatePriceLower,
      CreateProblem.bookingLink => l10n.hostCreateBookingLinkNeeded,
      CreateProblem.schedule => l10n.hostsPublicationNeedsFuture,
      CreateProblem.organizer => l10n.hostsPublicationNeedsOrganizer,
      _ => l10n.hostsPublicationNeedsReview,
    };

/// What [step] cannot be saved without. What only guests need is asked for on
/// Publish: see [createNeeds].
Set<CreateProblem> createStepProblems(
  CreateFlowState state,
  CreateStep step, {
  required DateTime now,
  required bool sendsPolicy,
  required bool resuming,
}) {
  final draft = state.draft;
  return switch (step) {
    CreateStep.basics => {
      if ((draft.name ?? '').trim().isEmpty) CreateProblem.name,
      if (state.format == null) CreateProblem.format,
    },
    CreateStep.when => {
      if (draft.eventLocalDate == null) CreateProblem.date,
      if (draft.eventLocalStartTime == null) CreateProblem.start,
      if (_dayHasPassed(draft.eventLocalDate, now)) CreateProblem.schedule,
    },
    CreateStep.tickets => {
      ?createTicketsProblem(state),
      if (!draft.externalBookingMode && sendsPolicy)
        ...editPolicyProblems(draft, savedInviteCode: resuming),
    },
    CreateStep.plan || CreateStep.share => const {},
  };
}

/// The first step that keeps the event from guests, with what it needs.
(CreateStep, Set<CreateProblem>)? createFirstUnready(
  CreateFlowState state, {
  required DateTime now,
  required bool sendsPolicy,
  required bool resuming,
}) {
  final needs = createNeeds(state);
  for (final step in [CreateStep.basics, CreateStep.when, CreateStep.tickets]) {
    final problems = {
      ...createStepProblems(
        state,
        step,
        now: now,
        sendsPolicy: sendsPolicy,
        resuming: resuming,
      ),
      // A start the server calls past may have been changed since.
      for (final need in needs)
        if (need.step == step && need != CreateProblem.schedule) need,
    };
    if (problems.isNotEmpty) return (step, problems);
  }
  return null;
}

/// The step a resumed draft opens on: the first that guests still need
/// something from, or the plan, where it publishes.
CreateStep createResumeStep(CreateFlowState state) {
  for (final need in createNeeds(state)) {
    if (need.step case final step?) return step;
  }
  return CreateStep.plan;
}

/// A resumed draft can hold a day that has gone by since. Only the day is
/// compared: the start's hour is in the event's city, not the phone's.
bool _dayHasPassed(String? date, DateTime now) {
  final day = DateTime.tryParse(date ?? '');
  return day != null && day.isBefore(DateTime(now.year, now.month, now.day));
}
