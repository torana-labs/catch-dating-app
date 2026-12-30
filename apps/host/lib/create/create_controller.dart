import 'dart:async';
import 'dart:convert';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_view.dart';
import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_draft_keeping.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_form_fields.dart';
import 'package:catch_host_app/create/create_photo_actions.dart';
import 'package:catch_host_app/create/create_policy_fields.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_host_app/create/create_saved_event.dart';
import 'package:catch_host_app/create/create_schedule_fields.dart';
import 'package:catch_host_app/create/create_usual_venue.dart';
import 'package:catch_host_app/create/event_publication_controller.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_draft_restore.dart';
import 'package:catch_host_app/create/private_event_preferences_controller.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'create_controller.g.dart';

/// The create flow: the draft as the form, the create command once the
/// basics and the date are in, and the details, preferences and publication
/// commands after it. The event's setup view reaches it through the three
/// setup controllers, which follow their listeners; nothing here polls.
// provider-graph: high-fan-out:createControllerProvider accepted -- The dependencies form one create flow: the local draft, the setup defaults and their view, the saved places a usual venue comes from, the details, preferences and publication step controllers it drives, the media service that picks photos before the event exists, a resumed private event's saved policy, Firebase Functions for the series callable and the error logger.
@riverpod
class CreateController extends _$CreateController
    with
        CreatePolicyFields,
        CreateScheduleFields,
        CreateFormFields,
        CreatePhotoActions,
        CreateDraftKeeping {
  late String _requestId;
  String? _submittedSignature;
  bool _hydrated = false;

  /// Resuming: the saved event's admission policy has been read (or failed).
  bool _savedPolicyRead = true;
  Object? _savedPolicyError;
  bool _detailsLoading = false;
  String _refundPolicy = 'standard';
  final _subscriptions = <ProviderSubscription<Object?>>[];

  /// The steps whose fields the event does not have yet. The desktop's step
  /// list moves without saving, so Publish saves what is left here.
  final _unsaved = <CreateStep>{};

  /// Resuming a saved event: this phone's copy of the draft, with what was
  /// typed and never sent.
  EventDraft? _kept;

  /// The waitlist and approval choices are the host's unsent ones, so the
  /// event's saved ones do not replace them.
  bool _keepsTicketChoices = false;

  /// The flow is filling the form itself, which is nothing to keep.
  bool _filling = false;

  DateTime get _now => args.now ?? DateTime.now();

  /// The currency a new event is priced in: the organizer's market's.
  String get _currency => organizerMarketCurrency(args.organizer);

  @override
  CreateFlowState build(CreateFlowArgs args) {
    // Keep the draft and command owner alive across the commands' awaits.
    ref.listen(createEventDraftControllerProvider, (_, _) {});
    ref.onDispose(() {
      stopKeeping();
      for (final subscription in _subscriptions) {
        subscription.close();
      }
    });
    final starting = args.initialDraft ?? args.initialPrefill?.values;
    var draft =
        (starting ??
                EventDraft(
                  id: newPrivateEventRequestId(),
                  organizerId: args.organizer.id,
                  savedAt: DateTime.now(),
                ))
            .copyWith(
              id: args.initialDraft?.id ?? newPrivateEventRequestId(),
              externalBookingMode:
                  starting?.externalBookingMode ?? args.externalBookingMode,
            );
    if (starting == null && args.initialSavedEventId == null) {
      draft = createDraftWithPolicyDefaults(
        draft,
        args.organizer.hostDefaults.eventPolicy,
        currencyCode: _currency,
      );
    }
    _requestId = draft.eventCreateRequestId ?? newPrivateEventRequestId();
    _submittedSignature = draft.eventCreatePayloadSignature;
    final eventId = args.initialSavedEventId ?? draft.eventCreateReceiptEventId;
    _hydrated = args.initialSavedEventId == null;
    _savedPolicyRead = _hydrated;
    if (_hydrated) {
      _unsaved.addAll([CreateStep.basics, CreateStep.when, CreateStep.tickets]);
    }
    if (args.initialSavedEventId case final savedId?) {
      Future.microtask(() => _resume(savedId));
    } else if (eventId != null) {
      Future.microtask(() => _follow(eventId));
    }
    Future.microtask(() => _prefillFromDefaults(fresh: starting == null));
    final kept = args.initialDraft;
    final first = CreateFlowState(
      organizer: args.organizer,
      draft: draft,
      eventId: eventId,
      loadingSaved: args.initialSavedEventId != null,
      waitlist: kept?.waitlistEnabled ?? true,
      approveEach: kept?.approveEach ?? false,
      planVisible: kept?.planVisible ?? true,
      repeatWeekly: kept?.repeatWeekly ?? false,
    );
    return kept == null ? first : _onWhatsLeft(first);
  }

  /// Opens a resumed draft on what is left of it.
  static CreateFlowState _onWhatsLeft(CreateFlowState state) => state.copyWith(
    step: createResumeStep(state),
    resumed: true,
    showsWhatsLeft: true,
  );

  /// Reads this phone's copy of the draft before the event fills the form, so
  /// what was typed and never sent goes back over it. Without the copy the
  /// form is the event as saved.
  Future<void> _resume(String eventId) async {
    try {
      _kept = await ref
          .read(createEventDraftControllerProvider.notifier)
          .draftOfEvent(organizerId: args.organizer.id, eventId: eventId);
    } on Object catch (error, stackTrace) {
      if (!ref.mounted) return;
      logDraftError(error, stackTrace, 'read the create draft of an event');
    }
    if (!ref.mounted) return;
    final kept = _kept;
    if (kept != null && createUnsentSteps(kept).contains(CreateStep.tickets)) {
      _keepsTicketChoices = true;
      // The policy the host was changing is whole in the copy.
      if (kept.policyEdited ?? false) policyTouched = true;
    }
    _follow(eventId);
  }

  /// The organizer's event defaults fill an untouched price, places and venue,
  /// and set the refund policy a paid event starts with; a fresh draft took
  /// the organizer's event policy defaults in [build]. They are a convenience:
  /// without the defaults view the flow keeps its own starting values.
  Future<void> _prefillFromDefaults({required bool fresh}) =>
      // Future.sync still turns a synchronous read failure into an error the
      // handler below ignores, without the timer the Future constructor runs.
      Future<ManagerEventSetupDefaultsView>.sync(
        () => ref.readFirstValue(
          managerEventSetupDefaultsViewProvider(args.organizer.id).future,
        ),
      ).then<void>((view) async {
        final defaults = view.defaults?.preferences;
        if (defaults == null || !ref.mounted) return;
        _refundPolicy = defaults.refundPolicy ?? _refundPolicy;
        if (!fresh) return;
        final booking = defaults.bookingMode;
        // A saved event and a host's own choice keep their cancellation.
        state = state.copyWith(
          waitlist: defaults.waitlistEnabled,
          approveEach: booking == null ? null : booking == 'askFirst',
          draft: createDraftWithSetupDefaults(
            state.draft,
            defaults,
            keepCancellation: policyTouched || args.initialSavedEventId != null,
            currencyCode: _currency,
          ),
        );
        final place = await readUsualPlace(ref, args.organizer.id, defaults);
        if (place == null || !ref.mounted) return;
        if ((state.draft.meetingPoint ?? '').trim().isNotEmpty) return;
        _filling = true;
        setPlace(place);
        _filling = false;
      }, onError: (Object _) {});

  /// The saved event's setup controllers, waited for.
  @override
  CreateSavedEvent get savedEvent => CreateSavedEvent(ref, detailsScope);

  @override
  PrivateEventDetailsScope detailsScope(String eventId) =>
      (userId: args.userId, organizerId: args.organizer.id, eventId: eventId);

  // ---- the form ----

  @override
  void edit(EventDraft Function(EventDraft draft) change) {
    _unsaved.add(state.step);
    state = state.copyWith(
      draft: change(state.draft),
      problems: const <CreateProblem>{},
      publishRefused: false,
      clearError: true,
    );
    if (!_filling) keepSoon();
  }

  void setFormat(CreateFormat format) {
    if (format == state.format) return;
    edit((draft) => createDraftWithFormat(draft, format));
  }

  void setRunStyle(EventInteractionModel style) {
    if (style.name == state.draft.interactionModel) return;
    edit((draft) => createDraftWithRunStyle(draft, style));
  }

  /// The event as the server holds it.
  PrivateEventBasicSummary? get _serverEvent {
    final eventId = state.eventId;
    if (eventId == null) return null;
    return ref
        .read(privateEventDetailsControllerProvider(detailsScope(eventId)))
        .event;
  }

  /// Resuming sends the policy only once the host changes an admission
  /// field; [_onSavedPolicy] filled the fields from the saved one first.
  bool get _sendsPolicy => args.initialSavedEventId == null || policyTouched;

  void setWaitlist(bool on) {
    _unsaved.add(CreateStep.tickets);
    state = state.copyWith(waitlist: on);
    keepSoon();
  }

  void setApproveEach(bool on) {
    _unsaved.add(CreateStep.tickets);
    state = state.copyWith(approveEach: on);
    keepSoon();
  }

  void setPlanVisible(bool on) {
    _unsaved.add(CreateStep.plan);
    state = state.copyWith(planVisible: on);
    keepSoon();
  }

  void setRepeatWeekly(bool on) {
    state = state.copyWith(repeatWeekly: on);
    keepSoon();
  }

  void goTo(CreateStep step) {
    if (state.working || step == CreateStep.share) return;
    state = state.copyWith(
      step: step,
      showsWhatsLeft: false,
      problems: const {},
      publishRefused: false,
      clearError: true,
    );
  }

  /// Opens the step that holds [need]'s field, with the field marked.
  void openNeed(CreateProblem need) {
    final step = need.step;
    if (step == null || state.working) return;
    goTo(step);
    state = state.copyWith(problems: {need});
  }

  /// Back one step, or to what is left of a resumed draft; false where back
  /// closes.
  bool back() {
    if (state.showsWhatsLeft) return false;
    if (state.resumed && state.step != CreateStep.share) {
      if (!state.working) {
        state = state.copyWith(
          showsWhatsLeft: true,
          problems: const {},
          publishRefused: false,
          clearError: true,
        );
      }
      return true;
    }
    if (state.step == CreateStep.basics || state.step == CreateStep.share) {
      return false;
    }
    goTo(CreateStep.values[state.step.index - 1]);
    return true;
  }

  // ---- drafts ----

  @override
  EventDraft get draftToKeep => state.draft.copyWith(
    savedAt: DateTime.now(),
    eventCreateRequestId: _requestId,
    eventCreatePayloadSignature: _submittedSignature,
    eventCreatePayloadJson: _submittedSignature,
    eventCreateReceiptEventId: state.eventId,
    eventCreateReceiptRevision: _serverEvent?.setupRevision,
    unsentSteps: [
      for (final step in CreateStep.values)
        if (_unsaved.contains(step)) step.name,
    ],
    policyEdited: policyTouched,
    waitlistEnabled: state.waitlist,
    approveEach: state.approveEach,
    planVisible: state.planVisible,
    repeatWeekly: state.repeatWeekly,
  );

  // ---- the steps' commands ----

  /// Checks the current step and sends its command, then moves on. On the
  /// plan step this publishes.
  Future<void> next() async {
    if (state.working) return;
    final problems = createStepProblems(
      state,
      state.step,
      now: _now,
      sendsPolicy: _sendsPolicy,
      resuming: args.initialSavedEventId != null,
    );
    if (problems.isNotEmpty) {
      state = state.copyWith(problems: problems);
      return;
    }
    state = state.copyWith(
      working: true,
      publishRefused: false,
      clearError: true,
    );
    try {
      switch (state.step) {
        case CreateStep.basics:
          if (state.eventId != null) await _saveStep(CreateStep.basics);
          _advance(CreateStep.when);
          unawaited(sendPickedPhotos());
        case CreateStep.when:
          await _saveStep(CreateStep.when);
          _advance(CreateStep.tickets);
          unawaited(sendPickedPhotos());
        case CreateStep.tickets:
          await _saveStep(CreateStep.tickets);
          _advance(CreateStep.plan);
          unawaited(sendPickedPhotos());
        case CreateStep.plan:
          await _publish();
        case CreateStep.share:
          break;
      }
    } catch (error) {
      if (ref.mounted) state = state.copyWith(error: error);
    } finally {
      if (ref.mounted) state = state.copyWith(working: false);
    }
  }

  /// Sends [step]'s fields to the event, making it first on the When step.
  Future<void> _saveStep(CreateStep step) async {
    final saves = {
      step,
      // The When step's save carries the basics too.
      if (step == CreateStep.when) CreateStep.basics,
    };
    _unsaved.removeAll(saves);
    try {
      switch (step) {
        case CreateStep.basics:
          await _saveDetails(
            createBasicsPatch(
              state.draft,
              saved: _serverEvent?.eventDetails.eventFormat,
            ),
          );
          // The name goes with the date, on the When step.
          _unsaved.add(CreateStep.basics);
        case CreateStep.when:
          await _saveBasics();
          await _saveDetails(
            createBasicsPatch(
              state.draft,
              saved: _serverEvent?.eventDetails.eventFormat,
              includeWhere: true,
            ),
          );
        case CreateStep.tickets:
          await _saveTickets();
          _keepsTicketChoices = false;
        case CreateStep.plan || CreateStep.share:
          break;
      }
    } catch (_) {
      _unsaved.addAll(saves);
      rethrow;
    }
  }

  void _advance(CreateStep step) {
    if (!ref.mounted) return;
    state = state.copyWith(step: step);
    // Fewer steps are unsent now.
    keepSoon();
  }

  Future<PrivateEventBasics> _basics() async {
    final draft = state.draft;
    var cityId = args.organizer.locationCityId;
    var marketId = args.organizer.locationMarketId;
    String? timezone;
    try {
      final defaults = await firstCompleteDefaultsView(
        ref
            .read(hostEventSetupDefaultViewReadsProvider)
            .watch(args.organizer.id),
      );
      if (defaults.cityId != null && defaults.marketId != null) {
        cityId = defaults.cityId!;
        marketId = defaults.marketId!;
      }
      timezone = defaults.timezone;
    } on Object catch (error, stackTrace) {
      // Without the defaults view the organizer's own city stands in.
      app_ops.logAppError(
        error,
        stackTrace: stackTrace,
        context: const app_ops.AppErrorContext(
          operation: app_ops.AppOperation.ui,
          action: 'read organizer defaults for a new event',
          resource: 'organizer_event_defaults',
        ),
        logError: ref.read(errorLoggerProvider),
      );
    }
    return createBasicsFor(
      draft,
      cityId: cityId,
      marketId: marketId,
      timezone: timezone ?? args.organizer.hostDefaults.timezone,
    );
  }

  /// The create command the first time; afterwards the basics update when
  /// the name, date or start changed.
  Future<void> _saveBasics() async {
    final basics = await _basics();
    if (!basics.isValid) throw const FormatException('Invalid event basics');
    final commands = ref.read(createEventDraftControllerProvider.notifier);
    final eventId = state.eventId;
    if (eventId == null) {
      final earlier = _submittedSignature;
      final signature = earlier ?? jsonEncode(basics.toJson());
      // The exact idempotency key and body are stored before the call, so a
      // lost response or a restart resumes this same request.
      _submittedSignature = signature;
      try {
        await keepNow();
      } catch (_) {
        // Nothing was sent, so the next try sends what the form holds then.
        _submittedSignature = earlier;
        rethrow;
      }
      final reportCreated = ref
          .read(appAnalyticsProvider)
          .hostEventCompletion(AnalyticsEvents.hostEventCreated);
      final receipt = await commands.createPrivateEvent(
        organizerId: args.organizer.id,
        requestId: _requestId,
        basics: PrivateEventBasics.fromJson(
          Map<String, dynamic>.from(jsonDecode(signature) as Map),
        ),
      );
      reportCreated();
      if (!ref.mounted) return;
      state = state.copyWith(eventId: receipt.eventId);
      await keepNow();
      _follow(receipt.eventId);
      await savedEvent.untilDetails(
        receipt.eventId,
        (s) => (s.event?.setupRevision ?? 0) >= receipt.setupRevision,
      );
    }
    // A resent first request carries what the form held then; what the host
    // changed since goes out as an update.
    final savedId = state.eventId;
    if (savedId == null) return;
    final event = _serverEvent;
    if (event == null ||
        (event.name == basics.name &&
            event.localDate == basics.localDate &&
            event.localStartTime == basics.localStartTime)) {
      return;
    }
    final request = PrivateEventBasicsUpdateRequest(
      organizerId: args.organizer.id,
      eventId: savedId,
      requestId: newPrivateEventRequestId(),
      expectedSetupRevision: event.setupRevision,
      basics: PrivateEventBasics(
        name: basics.name,
        city: EventSetupValue.set(event.city),
        localDate: basics.localDate,
        localStartTime: basics.localStartTime,
        timezone: EventSetupValue.set(event.timezone),
      ),
    );
    // A lost response needs no journal: the next try compares the form with
    // the event as the server holds it.
    final receipt = await commands.updatePrivateEventBasics(request);
    await savedEvent.untilDetails(
      savedId,
      (s) => (s.event?.setupRevision ?? 0) >= receipt.setupRevision,
    );
  }

  Future<void> _saveDetails(PrivateEventDetailsPatch patch) async {
    final eventId = state.eventId;
    if (eventId == null || !patch.isValid) return;
    var current = await savedEvent.editableDetails(eventId);
    if (patch.eventFormat != null && !current.canEditFormat) {
      patch = createPatchWithoutFormat(patch);
      if (!patch.isValid) return;
    }
    await ref
        .read(
          privateEventDetailsControllerProvider(detailsScope(eventId)).notifier,
        )
        .save(patch);
    current = await savedEvent.untilDetails(
      eventId,
      (s) => (s.pending == null && !s.saving) || s.error != null,
    );
    if (current.error != null) throw current.error!;
  }

  Future<void> _saveTickets() async {
    final draft = state.draft;
    // Without the saved policy a rebuilt one would reset what it holds.
    if (policyTouched && _savedPolicyError != null) throw _savedPolicyError!;
    await _saveDetails(
      createBookingPagePatch(
        draft,
        savedUrl: _serverEvent?.eventSettings.externalBookingUrl,
      ),
    );
    if (!draft.externalBookingMode) {
      await _saveDetails(
        PrivateEventDetailsPatch(
          admissionTerms: createAdmissionTerms(
            draft,
            refundPolicy: _refundPolicy,
            includePolicy: _sendsPolicy,
            currencyCode: _currency,
          ),
        ),
      );
    }
    final eventId = state.eventId;
    if (eventId == null) return;
    var current = await savedEvent.editablePreferences(eventId);
    final intents = current.intents;
    final resolved = current.resolvedValues;
    final asksFirst = createAsksFirst(draft, approveEach: state.approveEach);
    final booking = asksFirst ? 'askFirst' : 'anyone';
    final preset = createPreferencePreset(draft);
    final bookingSaved =
        resolved['bookingMode'] == booking ||
        (!asksFirst && resolved['bookingMode'] == null);
    final waitlistSaved =
        resolved['waitlistEnabled'] == state.waitlist ||
        (state.waitlist && resolved['waitlistEnabled'] == null);
    if (intents.admissionPreset.value == preset &&
        bookingSaved &&
        waitlistSaved) {
      return;
    }
    await ref
        .read(
          privateEventPreferencesControllerProvider(
            detailsScope(eventId),
          ).notifier,
        )
        .save(
          createTicketIntents(
            intents,
            preset: preset,
            booking: booking,
            waitlist: state.waitlist,
          ),
        );
    current = await savedEvent.untilPreferences(
      eventId,
      (s) => (!s.hasPending && !s.saving) || s.error != null,
    );
    if (current.error != null) throw current.error!;
  }

  /// Every week: the next eight weeks are set up as private events to edit,
  /// before this one publishes. The request id is fixed for the flow, so a
  /// retry replays the series instead of making a second one.
  Future<void> _createSeries() async {
    if (!state.repeatWeekly || state.seriesEventIds.isNotEmpty) return;
    final basics = await _basics();
    final first = DateTime.parse('${basics.localDate}T00:00:00Z');
    final next = first.add(const Duration(days: 7));
    final receipt =
        // provider-graph: ownership-repository-construction:CreateController._createSeries:construct:PrivateEventSetupRepository planned CAT156 -- The weekly series is one callable the create flow runs once, after its first event saves. PrivateEventSetupRepository has no generated provider yet, so the flow builds the stateless facade over firebaseFunctionsProvider; route it through a generated, overridable repository provider with the CAT156 migration.
        await PrivateEventSetupRepository(
          ref.read(firebaseFunctionsProvider),
        ).createSeries(
          organizerId: args.organizer.id,
          requestId: '$_requestId-series',
          count: 8,
          sourceEventId: state.eventId,
          basics: PrivateEventBasics(
            name: basics.name,
            city: basics.city,
            localDate: next.toIso8601String().substring(0, 10),
            localStartTime: basics.localStartTime,
            timezone: basics.timezone,
          ),
        );
    if (!ref.mounted) return;
    state = state.copyWith(seriesEventIds: receipt.eventIds);
  }

  /// Publishes, or says why not: it opens the step that still needs
  /// something, or marks the plan step's list when no field here can help.
  Future<void> _publish() async {
    final unready = createFirstUnready(
      state,
      now: _now,
      sendsPolicy: _sendsPolicy,
      resuming: args.initialSavedEventId != null,
    );
    if (unready != null) {
      state = state.copyWith(step: unready.$1, problems: unready.$2);
      return;
    }
    // A Publish whose answer was lost may already have gone through.
    final savedId = state.eventId;
    var current = savedId == null
        ? null
        : await savedEvent.changeablePublication(savedId);
    if (current?.event?.publicationState != 'published') {
      final photosNotAdded = state.photosNotAdded;
      if (_unsaved.contains(CreateStep.basics) ||
          _unsaved.contains(CreateStep.when)) {
        await _saveStep(CreateStep.when);
      }
      if (_unsaved.contains(CreateStep.tickets)) {
        await _saveStep(CreateStep.tickets);
      }
      final eventId = state.eventId;
      if (eventId == null) return;
      // Not beside a save: each needs the event to itself.
      await sendPickedPhotos();
      await _saveDetails(
        PrivateEventDetailsPatch(
          itinerary: state.draft.itinerary.isEmpty
              ? null
              : state.draft.itinerary,
          planVisibleToGuests: state.planVisible,
        ),
      );
      if (!ref.mounted) return;
      // Photos that failed while this waited are offered again first.
      if (state.photosNotAdded > photosNotAdded) return;
      if (!await _publishable(eventId)) return;
      await _createSeries();
      if (!await _publishable(eventId)) return;
      await ref
          .read(
            eventPublicationControllerProvider(detailsScope(eventId)).notifier,
          )
          .changeTo('published');
      current = await savedEvent.untilPublication(
        eventId,
        (s) => s.event?.publicationState == 'published' || s.error != null,
      );
      if (current.error != null) throw current.error!;
    }
    if (!ref.mounted) return;
    state = state.copyWith(published: true, step: CreateStep.share);
    unawaited(dropDraft());
  }

  /// Whether the server takes the event as it is now. A refusal is shown with
  /// its reasons, and as an error when it gives none.
  Future<bool> _publishable(String eventId) async {
    final current = await savedEvent.changeablePublication(eventId);
    if (current.canPublish) return true;
    if (!ref.mounted) return false;
    if (createNeeds(state).isEmpty) {
      throw StateError('This event cannot be published yet.');
    }
    state = state.copyWith(publishRefused: true);
    return false;
  }

  // ---- the setup views ----

  void _follow(String eventId) {
    if (!ref.mounted || _subscriptions.isNotEmpty) return;
    final scope = detailsScope(eventId);
    _subscriptions
      ..add(
        ref.listen<PrivateEventDetailsState>(
          privateEventDetailsControllerProvider(scope),
          (_, details) => _onDetails(details),
          fireImmediately: true,
        ),
      )
      ..add(
        ref.listen<EventPublicationState>(
          eventPublicationControllerProvider(scope),
          (_, publication) => _onPublication(publication),
          fireImmediately: true,
        ),
      )
      ..add(
        ref.listen<EventPreferencesEditorState>(
          privateEventPreferencesControllerProvider(scope),
          (_, preferences) => _onPreferences(preferences),
          fireImmediately: true,
        ),
      );
    if (!_savedPolicyRead) {
      _subscriptions.add(
        ref.listen<AsyncValue<PrivateEventSavedPolicy?>>(
          watchPrivateEventPolicyProvider(eventId),
          (_, saved) => _onSavedPolicy(saved),
          fireImmediately: true,
        ),
      );
    }
    unawaited(
      ref.read(privateEventDetailsControllerProvider(scope).notifier).load(),
    );
    unawaited(
      ref.read(eventPublicationControllerProvider(scope).notifier).load(),
    );
    unawaited(
      ref
          .read(privateEventPreferencesControllerProvider(scope).notifier)
          .load(),
    );
  }

  void _onDetails(PrivateEventDetailsState details) {
    final event = details.event;
    var draft = state.draft;
    bool? planVisible;
    if (event != null && !_hydrated) {
      _hydrated = true;
      draft = createDraftFromSaved(draft, event);
      planVisible = event.eventSettings.planVisibleToGuests;
      if (_kept case final kept?) {
        draft = createDraftWithUnsent(draft, kept);
        planVisible = _restoreUnsent(kept, event) ?? planVisible;
      }
    }
    _detailsLoading = event == null && details.error == null && !_hydrated;
    state = state.copyWith(
      draft: draft,
      planVisible: planVisible,
      loadingSaved: _detailsLoading || !_savedPolicyRead,
      canAddPhotos: details.canAddPhotos,
      uploadingPhotos: details.uploading,
      photosNotAdded: details.photosNotAdded,
      photoChangeUnsaved: details.photoChangeUnsaved,
      photoUrls: [
        for (final photo in event?.eventDetails.eventPhotos ?? const <Never>[])
          photo.url,
      ],
      published: event?.publicationState == 'published',
    );
    _openWhatsLeft();
  }

  /// Puts back the choices [kept] holds outside the form, and says when the
  /// event has moved on since. Returns its unsent plan visibility, if any.
  bool? _restoreUnsent(EventDraft kept, PrivateEventBasicSummary event) {
    final unsent = createUnsentSteps(kept);
    final revision = kept.eventCreateReceiptRevision;
    _requestId = kept.eventCreateRequestId ?? _requestId;
    _unsaved.addAll(unsent);
    state = state.copyWith(
      waitlist: _keepsTicketChoices ? kept.waitlistEnabled : null,
      approveEach: _keepsTicketChoices ? kept.approveEach : null,
      repeatWeekly: kept.repeatWeekly,
      changedSince:
          unsent.isNotEmpty &&
          revision != null &&
          revision != event.setupRevision,
    );
    return unsent.contains(CreateStep.plan) ? kept.planVisible : null;
  }

  /// Once a resumed event is read whole, it opens on what is left of it. One
  /// that is already published has nothing left here.
  void _openWhatsLeft() {
    if (args.initialSavedEventId == null || state.loadingSaved) return;
    if (state.resumed || state.published || !_hydrated) return;
    state = _onWhatsLeft(state);
  }

  /// Resuming: the saved admission policy fills the fields once, before the
  /// steps show, so changing one field keeps the rest.
  void _onSavedPolicy(AsyncValue<PrivateEventSavedPolicy?> saved) {
    if (_savedPolicyRead || saved.isLoading) return;
    _savedPolicyRead = true;
    _savedPolicyError = saved.error;
    final policy = saved.value;
    state = state.copyWith(
      draft: policy == null || policyTouched
          ? null
          : createDraftWithSavedPolicy(state.draft, policy),
      loadingSaved: _detailsLoading,
    );
    _openWhatsLeft();
  }

  void _onPublication(EventPublicationState publication) {
    final readiness = publication.event?.publicationReadiness;
    state = state.copyWith(stillToSet: readiness?.missing ?? const []);
  }

  void _onPreferences(EventPreferencesEditorState preferences) {
    final preset = preferences.intents.admissionPreset.value;
    if (preset != null && state.draft.admissionPreset == null) {
      state = state.copyWith(
        draft: state.draft.copyWith(admissionPreset: preset),
      );
    }
    final resolved = preferences.event?.eventPreferences?.resolvedValues;
    final booking = resolved?['bookingMode'];
    final waitlist = resolved?['waitlistEnabled'];
    if (_keepsTicketChoices) return;
    if (booking is String || waitlist is bool) {
      state = state.copyWith(
        approveEach: booking is String ? booking == 'askFirst' : null,
        waitlist: waitlist is bool ? waitlist : null,
      );
    }
  }
}
