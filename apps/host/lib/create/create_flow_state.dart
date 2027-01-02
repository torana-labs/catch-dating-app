import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_prefill.dart';
import 'package:catch_host_app/create/create_saved_places.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_platform/time/time_formatters.dart';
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

/// Why a step cannot move on, what publishing still needs, or what an edit
/// cannot be saved without.
enum CreateProblem {
  name,
  format,
  date,
  start,
  end,
  place,
  price,

  /// The price is over the highest one an event may have.
  priceTooHigh,

  /// The distance of a moving event is missing or not above zero.
  distance,

  /// A run has no pace.
  pace,

  /// Tickets are sold elsewhere and the page to buy them is missing or not a
  /// whole link.
  bookingLink,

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

  /// Guests cannot see the organizer's page yet. Nothing here can set that.
  organizer,

  /// The server needs something this flow has no field for.
  review;

  /// The step that holds the field, if any does.
  CreateStep? get step => switch (this) {
    name || format || distance || pace => CreateStep.basics,
    date || start || end || place || placeName || schedule => CreateStep.when,
    price ||
    priceTooHigh ||
    bookingLink ||
    capacity ||
    inviteCode ||
    cohortCaps ||
    demandPricing => CreateStep.tickets,
    organizer || review => null,
  };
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
    this.changed = const <EventEditField>{},
    this.dropped = const <EventEditField>{},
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

  /// What differs from the event guests see.
  final Set<EventEditField> changed;

  /// Kept changes that someone booking has since ruled out.
  final Set<EventEditField> dropped;

  /// A cancelled event is shown but nothing on it can change.
  bool get cancelled => event.isCancelled;

  String get currencyCode => event.currency;

  CreateEditFacts copyWith({
    bool? inviteCodeLoading,
    int? inviteCodeSeed,
    Set<EventEditField>? changed,
  }) => CreateEditFacts(
    event: event,
    scheduleLocked: scheduleLocked,
    policyLocked: policyLocked,
    inviteCodeLoading: inviteCodeLoading ?? this.inviteCodeLoading,
    inviteCodeSeed: inviteCodeSeed ?? this.inviteCodeSeed,
    changed: changed ?? this.changed,
    dropped: dropped,
  );
}

/// Everything the four steps and the share screen show, as plain values.
///
/// [draft] is the form: it is what this phone keeps and what a restored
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
    this.savedError,
    this.working = false,
    this.savingDraft = false,
    this.uploadingPhotos = false,
    this.canAddPhotos = false,
    this.photoUrls = const <String>[],
    this.pickedPhotos = const <CreatePickedPhoto>[],
    this.photosNotAdded = 0,
    this.photoChangeUnsaved = false,
    this.photoError,
    this.hasSavedPlaces = false,
    this.placeSave,
    this.placeSaveError,
    this.problems = const <CreateProblem>{},
    this.stillToSet = const <String>[],
    this.publishRefused = false,
    this.published = false,
    this.waitlist = true,
    this.approveEach = false,
    this.planVisible = true,
    this.repeatWeekly = false,
    this.multiDayChoice,
    this.seriesEventIds = const <String>[],
    this.resumed = false,
    this.showsWhatsLeft = false,
    this.changedSince = false,
    this.edit,
    this.error,
    this.trial,
    this.flatFee = false,
  });

  final Organizer organizer;
  final EventDraft draft;
  final CreateStep step;
  final String? eventId;

  /// A saved event is being read before its steps can be edited.
  final bool loadingSaved;

  /// Why that read failed; the steps wait until it is in.
  final Object? savedError;

  /// A setup command is in flight.
  final bool working;
  final bool savingDraft;
  final bool uploadingPhotos;

  /// The event's own photos can be added to, moved and removed: it exists and
  /// the details read is in.
  final bool canAddPhotos;
  final List<String> photoUrls;

  /// Photos picked before the event existed, sent once it does.
  final List<CreatePickedPhoto> pickedPhotos;

  /// Photos the host picked that failed and wait for a retry.
  final int photosNotAdded;

  /// Moving or removing a photo got no answer and waits for a retry.
  final bool photoChangeUnsaved;

  /// Why the last photo work failed, where the two above don't say it.
  final Object? photoError;

  /// The organizer has saved places to choose from.
  final bool hasSavedPlaces;

  /// Where keeping the picked place for next time stands; null offers
  /// nothing.
  final CreatePlaceSave? placeSave;

  /// Why keeping it failed the last time.
  final Object? placeSaveError;

  /// What the current step still needs, shown on its fields.
  final Set<CreateProblem> problems;

  /// The server's list of what publishing still needs.
  final List<String> stillToSet;

  /// The host asked to publish while something was still to set.
  final bool publishRefused;
  final bool published;

  /// Waitlist when it's full: the event's waitlist preference.
  final bool waitlist;

  /// You approve each request: the ask-first booking preference.
  final bool approveEach;

  /// Guests see the plan on their phones.
  final bool planVisible;

  /// Every week on the event's weekday: Publish sets up the next eight.
  final bool repeatWeekly;

  /// The host's answer to More than one day; null until they give one.
  final bool? multiDayChoice;

  /// The series' events after Publish, the first one included.
  final List<String> seriesEventIds;

  /// The host came back to a draft, so Back leads to what is left of it.
  final bool resumed;

  /// What is left of a resumed draft shows, before one of its steps.
  final bool showsWhatsLeft;

  /// The event changed on the server after the host's unsent changes were
  /// kept, so both need a look before it is published.
  final bool changedSince;

  /// Set when the editor changes a saved event instead of creating one.
  final CreateEditFacts? edit;
  final Object? error;

  /// The organizer's free trial, for the tickets step's fee note. Null while
  /// it is read, when it cannot be read and for a host who is not the owner:
  /// the note then says nothing about free days.
  final HostTrialStatus? trial;

  /// The organizer pays a flat fee, so no share of what it sells.
  final bool flatFee;

  /// The event ends on a later date than it starts. Without an answer from
  /// the host, an event past its own night does.
  bool get multiDay {
    if (draft.durationMinutes >= Duration.minutesPerDay) return true;
    final start = createMinutesOf(draft.eventLocalStartTime);
    return multiDayChoice ??
        (start != null &&
            AppTimeFormatters.endsAnotherDay(
              DateTime(2000, 1, 1, 0, start),
              DateTime(2000, 1, 1, 0, start + draft.durationMinutes),
            ));
  }

  /// A cancelled event shows its fields and takes no change.
  bool get locked => edit?.cancelled ?? false;

  /// Fields can change: false while saving and on a cancelled event.
  bool get canChange => !working && !locked;

  CreateFormat? get format => CreateFormat.fromActivityKind(draft.activityKind);
  List<EventItineraryItem> get plan => draft.itinerary;

  /// Without what the last try said: the host has answered it.
  CreateFlowState get withoutFailures => copyWith(
    problems: const <CreateProblem>{},
    publishRefused: false,
    clearError: true,
  );

  CreateFlowState copyWith({
    EventDraft? draft,
    CreateStep? step,
    String? eventId,
    bool? loadingSaved,
    Object? savedError,
    bool clearSavedError = false,
    bool? working,
    bool? savingDraft,
    bool? uploadingPhotos,
    bool? canAddPhotos,
    List<String>? photoUrls,
    List<CreatePickedPhoto>? pickedPhotos,
    int? photosNotAdded,
    bool? photoChangeUnsaved,
    Object? photoError,
    bool? hasSavedPlaces,
    CreatePlaceSave? placeSave,
    Object? placeSaveError,
    Set<CreateProblem>? problems,
    List<String>? stillToSet,
    bool? publishRefused,
    bool? published,
    bool? waitlist,
    bool? approveEach,
    bool? planVisible,
    bool? repeatWeekly,
    bool? multiDayChoice,
    List<String>? seriesEventIds,
    bool? resumed,
    bool? showsWhatsLeft,
    bool? changedSince,
    CreateEditFacts? edit,
    Object? error,
    bool clearError = false,
    bool clearPhotoError = false,
    HostTrialStatus? trial,
    bool? flatFee,
  }) => CreateFlowState(
    organizer: organizer,
    draft: draft ?? this.draft,
    step: step ?? this.step,
    eventId: eventId ?? this.eventId,
    loadingSaved: loadingSaved ?? this.loadingSaved,
    savedError: clearSavedError ? null : savedError ?? this.savedError,
    working: working ?? this.working,
    savingDraft: savingDraft ?? this.savingDraft,
    uploadingPhotos: uploadingPhotos ?? this.uploadingPhotos,
    canAddPhotos: canAddPhotos ?? this.canAddPhotos,
    photoUrls: photoUrls ?? this.photoUrls,
    pickedPhotos: pickedPhotos ?? this.pickedPhotos,
    photosNotAdded: photosNotAdded ?? this.photosNotAdded,
    photoChangeUnsaved: photoChangeUnsaved ?? this.photoChangeUnsaved,
    photoError: clearPhotoError ? null : photoError ?? this.photoError,
    hasSavedPlaces: hasSavedPlaces ?? this.hasSavedPlaces,
    placeSave: placeSave ?? this.placeSave,
    placeSaveError: placeSaveError ?? this.placeSaveError,
    problems: problems ?? this.problems,
    stillToSet: stillToSet ?? this.stillToSet,
    publishRefused: publishRefused ?? this.publishRefused,
    published: published ?? this.published,
    waitlist: waitlist ?? this.waitlist,
    approveEach: approveEach ?? this.approveEach,
    planVisible: planVisible ?? this.planVisible,
    repeatWeekly: repeatWeekly ?? this.repeatWeekly,
    multiDayChoice: multiDayChoice ?? this.multiDayChoice,
    seriesEventIds: seriesEventIds ?? this.seriesEventIds,
    resumed: resumed ?? this.resumed,
    showsWhatsLeft: showsWhatsLeft ?? this.showsWhatsLeft,
    changedSince: changedSince ?? this.changedSince,
    edit: edit ?? this.edit,
    error: clearError ? null : error ?? this.error,
    trial: trial ?? this.trial,
    flatFee: flatFee ?? this.flatFee,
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
