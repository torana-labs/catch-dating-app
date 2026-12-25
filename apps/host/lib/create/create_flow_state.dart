import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_host_app/create/create_event_prefill.dart';
import 'package:catch_host_app/create/create_saved_places.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';

/// The four steps and the share screen after publishing.
enum CreateStep {
  basics,
  when,
  tickets,
  plan,
  share;

  /// One-based position among the four steps; the share screen has none.
  int get number => index + 1;
}

/// The six formats a host picks from on the first step.
enum CreateFormat {
  quiz(ActivityKind.pubQuiz, CatchFormat.games),
  run(ActivityKind.socialRun, CatchFormat.run),
  supper(ActivityKind.dinner, CatchFormat.dinner),
  courts(ActivityKind.pickleball, CatchFormat.courts),
  party(ActivityKind.barCrawl, CatchFormat.nightsOut),
  other(ActivityKind.openActivity, null);

  const CreateFormat(this.activityKind, this.tint);

  /// What the event is saved as.
  final ActivityKind activityKind;

  /// The poster's colour; null keeps it ink and white.
  final CatchFormat? tint;

  /// The format a draft or a saved event was set up with, if one of the six.
  static CreateFormat? fromActivityKind(String? name) {
    if (name == null) return null;
    for (final format in values) {
      if (format.activityKind.name == name) return format;
    }
    final kind = ActivityKind.values.where((kind) => kind.name == name);
    if (kind.isEmpty) return null;
    return switch (kind.first) {
      ActivityKind.socialRun ||
      ActivityKind.running ||
      ActivityKind.walking ||
      ActivityKind.cycling => CreateFormat.run,
      ActivityKind.pickleball ||
      ActivityKind.padel ||
      ActivityKind.tennis ||
      ActivityKind.badminton => CreateFormat.courts,
      ActivityKind.dinner => CreateFormat.supper,
      ActivityKind.barCrawl || ActivityKind.singlesMixer => CreateFormat.party,
      ActivityKind.pubQuiz => CreateFormat.quiz,
      _ => CreateFormat.other,
    };
  }
}

/// What the create command has not been sent yet, why a step cannot move,
/// or what an edit cannot be saved without.
enum CreateProblem {
  name,
  format,
  date,
  start,
  end,
  place,
  price,

  /// Editing: the distance of a moving event is missing or not above zero.
  distance,

  /// The start is not in the future.
  schedule,

  /// Editing: the place has no name guests will see.
  placeName,

  /// Editing: the places are not at least one.
  capacity,

  /// An invite-only event's code is missing or the wrong length.
  inviteCode,

  /// A cohort cap is not a whole number above zero.
  cohortCaps,

  /// Demand pricing's step or maximum is missing.
  demandPricing,
}

/// What editing a saved event adds to the editor: the event as saved, what
/// its bookings lock, and the invite code read from its private access.
@immutable
class CreateEditFacts {
  const CreateEditFacts({
    required this.event,
    required this.scheduleLocked,
    required this.policyLocked,
    this.inviteCodeLoading = false,
    this.inviteCodeSeed = 0,
  });

  /// The event as it was when editing started.
  final Event event;

  /// The date and times can no longer change.
  final bool scheduleLocked;

  /// Capacity, price, admission and invite setup can no longer change.
  final bool policyLocked;

  /// The current invite code is still being read.
  final bool inviteCodeLoading;

  /// Bumped when the invite code read fills the field, so it redraws.
  final int inviteCodeSeed;

  /// A cancelled event is shown but nothing on it can change.
  bool get cancelled => event.isCancelled;

  String get currencyCode => event.currency;

  CreateEditFacts copyWith({bool? inviteCodeLoading, int? inviteCodeSeed}) =>
      CreateEditFacts(
        event: event,
        scheduleLocked: scheduleLocked,
        policyLocked: policyLocked,
        inviteCodeLoading: inviteCodeLoading ?? this.inviteCodeLoading,
        inviteCodeSeed: inviteCodeSeed ?? this.inviteCodeSeed,
      );
}

/// Everything the four steps and the share screen show, as plain values.
///
/// [draft] is the form: it is what Save draft stores and what a restored
/// draft fills in. [eventId] is set once the create command has a receipt;
/// from then on every step's changes are sent with the setup commands.
@immutable
class CreateFlowState {
  const CreateFlowState({
    required this.organizer,
    required this.draft,
    this.step = CreateStep.basics,
    this.eventId,
    this.loadingSaved = false,
    this.working = false,
    this.savingDraft = false,
    this.uploadingPhotos = false,
    this.canAddPhotos = false,
    this.photoUrls = const <String>[],
    this.photosNotAdded = 0,
    this.photoChangeUnsaved = false,
    this.hasSavedPlaces = false,
    this.placeSave,
    this.problems = const <CreateProblem>{},
    this.stillToSet = const <String>[],
    this.published = false,
    this.waitlist = true,
    this.approveEach = false,
    this.planVisible = true,
    this.repeatWeekly = false,
    this.seriesEventIds = const <String>[],
    this.edit,
    this.error,
    this.trial,
  });

  final Organizer organizer;
  final EventDraft draft;
  final CreateStep step;
  final String? eventId;

  /// A saved event is being read before its steps can be edited.
  final bool loadingSaved;

  /// A setup command is in flight.
  final bool working;
  final bool savingDraft;
  final bool uploadingPhotos;

  /// Photos can be added, moved and removed once the event exists and the
  /// details read is in.
  final bool canAddPhotos;
  final List<String> photoUrls;

  /// Photos the host picked that failed and wait for a retry.
  final int photosNotAdded;

  /// Moving or removing a photo got no answer and waits for a retry.
  final bool photoChangeUnsaved;

  /// The organizer has saved places to choose from.
  final bool hasSavedPlaces;

  /// Where keeping the picked place for next time stands; null offers
  /// nothing.
  final CreatePlaceSave? placeSave;

  /// What the current step still needs, shown on its fields.
  final Set<CreateProblem> problems;

  /// The server's list of what publishing still needs.
  final List<String> stillToSet;
  final bool published;

  /// Waitlist when it's full: the event's waitlist preference.
  final bool waitlist;

  /// You approve each request: the ask-first booking preference.
  final bool approveEach;

  /// Guests see the plan on their phones.
  final bool planVisible;

  /// Every week on the event's weekday: Publish sets up the next eight.
  final bool repeatWeekly;

  /// The series' events after Publish, the first one included.
  final List<String> seriesEventIds;

  /// Set when the editor changes a saved event instead of creating one.
  final CreateEditFacts? edit;
  final Object? error;

  /// The organizer's free trial, for the tickets step's fee note. Null while
  /// it is read, when it cannot be read and for a host who is not the owner:
  /// the note then says nothing about free days.
  final HostTrialStatus? trial;

  /// Fields can change: false while saving and on a cancelled event.
  bool get canChange => !working && !(edit?.cancelled ?? false);

  CreateFormat? get format => CreateFormat.fromActivityKind(draft.activityKind);
  List<EventItineraryItem> get plan => draft.itinerary;

  /// The steps the rail and Still to set name as not yet done.
  List<CreateStep> get unsetSteps => [
    if ((draft.name ?? '').trim().isEmpty || format == null) CreateStep.basics,
    if (draft.eventLocalDate == null ||
        draft.eventLocalStartTime == null ||
        draft.meetingPoint == null)
      CreateStep.when,
    if (!draft.externalBookingMode && (draft.capacity ?? '').isEmpty)
      CreateStep.tickets,
    if (draft.itinerary.isEmpty) CreateStep.plan,
  ];

  CreateFlowState copyWith({
    EventDraft? draft,
    CreateStep? step,
    String? eventId,
    bool? loadingSaved,
    bool? working,
    bool? savingDraft,
    bool? uploadingPhotos,
    bool? canAddPhotos,
    List<String>? photoUrls,
    int? photosNotAdded,
    bool? photoChangeUnsaved,
    bool? hasSavedPlaces,
    CreatePlaceSave? placeSave,
    Set<CreateProblem>? problems,
    List<String>? stillToSet,
    bool? published,
    bool? waitlist,
    bool? approveEach,
    bool? planVisible,
    bool? repeatWeekly,
    List<String>? seriesEventIds,
    CreateEditFacts? edit,
    Object? error,
    bool clearError = false,
    HostTrialStatus? trial,
  }) => CreateFlowState(
    organizer: organizer,
    draft: draft ?? this.draft,
    step: step ?? this.step,
    eventId: eventId ?? this.eventId,
    loadingSaved: loadingSaved ?? this.loadingSaved,
    working: working ?? this.working,
    savingDraft: savingDraft ?? this.savingDraft,
    uploadingPhotos: uploadingPhotos ?? this.uploadingPhotos,
    canAddPhotos: canAddPhotos ?? this.canAddPhotos,
    photoUrls: photoUrls ?? this.photoUrls,
    photosNotAdded: photosNotAdded ?? this.photosNotAdded,
    photoChangeUnsaved: photoChangeUnsaved ?? this.photoChangeUnsaved,
    hasSavedPlaces: hasSavedPlaces ?? this.hasSavedPlaces,
    placeSave: placeSave ?? this.placeSave,
    problems: problems ?? this.problems,
    stillToSet: stillToSet ?? this.stillToSet,
    published: published ?? this.published,
    waitlist: waitlist ?? this.waitlist,
    approveEach: approveEach ?? this.approveEach,
    planVisible: planVisible ?? this.planVisible,
    repeatWeekly: repeatWeekly ?? this.repeatWeekly,
    seriesEventIds: seriesEventIds ?? this.seriesEventIds,
    edit: edit ?? this.edit,
    error: clearError ? null : error ?? this.error,
    trial: trial ?? this.trial,
  );
}

/// One create session: who is creating, for which organizer, and what it
/// starts from. The screen keeps one instance, so the provider family keys
/// on its identity.
class CreateFlowArgs {
  CreateFlowArgs({
    required this.organizer,
    required this.userId,
    this.initialDraft,
    this.initialPrefill,
    this.initialSavedEventId,
    this.externalBookingMode = false,
    this.now,
  });

  final Organizer organizer;
  final String userId;
  final EventDraft? initialDraft;
  final CreateEventPrefill? initialPrefill;
  final String? initialSavedEventId;
  final bool externalBookingMode;

  /// A fixed clock for previews and tests.
  final DateTime? now;
}
