import 'dart:async';
import 'dart:convert';

import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_view.dart';
import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_fields.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/event_publication_controller.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_draft_restore.dart';
import 'package:catch_host_app/create/private_event_preferences_controller.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'create_controller.g.dart';

/// The create flow: the draft as the form, the create command once the
/// basics and the date are in, and the details, preferences and publication
/// commands after it. The event's setup view reaches it through the three
/// setup controllers, which follow their listeners; nothing here polls.
// provider-graph: high-fan-out:createControllerProvider accepted -- The ten dependencies form one create flow: the local draft and the organizer's saved drafts, the setup defaults and their view, the details, preferences and publication step controllers it drives, a resumed private event's saved policy, Firebase Functions for the series callable and the error logger.
@riverpod
class CreateController extends _$CreateController with CreatePolicyFields {
  late String _requestId;
  String? _submittedSignature;
  bool _hydrated = false;

  /// Resuming: the saved event's admission policy has been read (or failed).
  bool _savedPolicyRead = true;
  Object? _savedPolicyError;
  bool _detailsLoading = false;
  String _refundPolicy = 'standard';
  final _subscriptions = <ProviderSubscription<Object?>>[];

  /// The currency a new event is priced in: the organizer's market's.
  String get _currency => organizerMarketCurrency(args.organizer);

  @override
  CreateFlowState build(CreateFlowArgs args) {
    // Keep the draft and command owner alive across the commands' awaits.
    ref.listen(createEventDraftControllerProvider, (_, _) {});
    ref.onDispose(() {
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
    if (eventId != null) {
      Future.microtask(() => _follow(eventId));
    }
    Future.microtask(() => _prefillFromDefaults(fresh: starting == null));
    return CreateFlowState(
      organizer: args.organizer,
      draft: draft,
      eventId: eventId,
      loadingSaved: args.initialSavedEventId != null,
    );
  }

  /// The organizer's event defaults fill an untouched price and places, and
  /// set the refund policy a paid event starts with; a fresh draft took the
  /// organizer's event policy defaults in [build]. They are a convenience:
  /// without the defaults view the flow keeps its own starting values.
  Future<void> _prefillFromDefaults({required bool fresh}) =>
      // Future.sync still turns a synchronous read failure into an error the
      // handler below ignores, without the timer the Future constructor runs.
      Future<ManagerEventSetupDefaultsView>.sync(
        () => ref.read(
          managerEventSetupDefaultsViewProvider(args.organizer.id).future,
        ),
      ).then<void>((view) {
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
      }, onError: (Object _) {});

  PrivateEventDetailsScope _scope(String eventId) =>
      (userId: args.userId, organizerId: args.organizer.id, eventId: eventId);

  // ---- the form ----

  @override
  void edit(EventDraft Function(EventDraft draft) change) {
    state = state.copyWith(
      draft: change(state.draft),
      problems: const <CreateProblem>{},
      clearError: true,
    );
  }

  void setFormat(CreateFormat format) => edit(
    (draft) => draft.copyWith(
      activityKind: format.activityKind.name,
      interactionModel: format.activityKind.defaultInteractionModel.name,
    ),
  );

  void setDate(DateTime date) =>
      edit((draft) => draft.copyWith(eventLocalDate: createLocalDate(date)));

  void setStart(int hour, int minute) => edit(
    (draft) =>
        draft.copyWith(eventLocalStartTime: createLocalTime(hour, minute)),
  );

  /// The end as minutes after the start, crossing midnight when earlier.
  void setEnd(int hour, int minute) {
    final start = createMinutesOf(state.draft.eventLocalStartTime);
    if (start == null) return;
    var duration = hour * 60 + minute - start;
    if (duration <= 0) duration += 24 * 60;
    edit((draft) => draft.copyWith(durationMinutes: duration));
  }

  void setPlace(EventMeetingLocation place) => edit(
    (draft) => draft.copyWith(
      meetingPoint: place.name,
      meetingLocationAddress: place.address,
      meetingLocationPlaceId: place.placeId,
      startingPointLat: place.latitude,
      startingPointLng: place.longitude,
    ),
  );

  void useTemplate(List<EventItineraryItem> steps) =>
      edit((draft) => draft.copyWith(itinerary: steps));

  void putStep(EventItineraryItem step) => edit((draft) {
    final steps = [...draft.itinerary];
    final index = steps.indexWhere((item) => item.id == step.id);
    if (index == -1) {
      steps.add(step);
    } else {
      steps[index] = step;
    }
    return draft.copyWith(itinerary: createSequenced(steps));
  });

  void removeStep(String id) => edit(
    (draft) => draft.copyWith(
      itinerary: createSequenced(
        draft.itinerary.where((item) => item.id != id).toList(),
      ),
    ),
  );

  /// Resuming sends the policy only once the host changes an admission
  /// field; [_onSavedPolicy] filled the fields from the saved one first.
  bool get _sendsPolicy => args.initialSavedEventId == null || policyTouched;

  void setWaitlist(bool on) => state = state.copyWith(waitlist: on);

  void setApproveEach(bool on) => state = state.copyWith(approveEach: on);

  void setPlanVisible(bool on) => state = state.copyWith(planVisible: on);

  void setRepeatWeekly(bool on) => state = state.copyWith(repeatWeekly: on);

  void goTo(CreateStep step) {
    if (state.working || step == CreateStep.share) return;
    state = state.copyWith(step: step, problems: const {}, clearError: true);
  }

  /// Back one step; false on the first step, where back closes.
  bool back() {
    if (state.step == CreateStep.basics || state.step == CreateStep.share) {
      return false;
    }
    goTo(CreateStep.values[state.step.index - 1]);
    return true;
  }

  // ---- drafts ----

  Future<void> saveDraft() async {
    if (state.savingDraft) return;
    state = state.copyWith(savingDraft: true, clearError: true);
    try {
      await _persistDraft();
    } catch (error) {
      state = state.copyWith(error: error);
    } finally {
      if (ref.mounted) state = state.copyWith(savingDraft: false);
    }
  }

  Future<void> _persistDraft() async {
    final draft = state.draft.copyWith(
      savedAt: DateTime.now(),
      eventCreateRequestId: _requestId,
      eventCreatePayloadSignature: _submittedSignature,
      eventCreatePayloadJson: _submittedSignature,
      eventCreateReceiptEventId: state.eventId,
    );
    await ref
        .read(createEventDraftControllerProvider.notifier)
        .saveDraft(draft);
    if (!ref.mounted) return;
    state = state.copyWith(draft: draft);
    ref.invalidate(
      organizerEventDraftsProvider(organizerId: args.organizer.id),
    );
  }

  Future<void> _deleteDraft() async {
    try {
      await ref
          .read(createEventDraftControllerProvider.notifier)
          .deleteDraft(organizerId: args.organizer.id, draftId: state.draft.id);
      ref.invalidate(
        organizerEventDraftsProvider(organizerId: args.organizer.id),
      );
    } catch (error, stackTrace) {
      // The event is live; a stale local draft only reappears in the list.
      app_ops.logAppError(
        error,
        stackTrace: stackTrace,
        context: const app_ops.AppErrorContext(
          operation: app_ops.AppOperation.localPersistence,
          action: 'delete the create draft after publishing',
          resource: 'create_event_draft',
        ),
        logError: ref.read(errorLoggerProvider),
      );
    }
  }

  // ---- the steps' commands ----

  /// Checks the current step and sends its command, then moves on. On the
  /// plan step this publishes.
  Future<void> next() async {
    if (state.working) return;
    final problems = _problems(state.step);
    if (problems.isNotEmpty) {
      state = state.copyWith(problems: problems);
      return;
    }
    state = state.copyWith(working: true, clearError: true);
    try {
      switch (state.step) {
        case CreateStep.basics:
          if (state.eventId != null) {
            await _saveDetails(createBasicsPatch(state.draft, state.format));
          }
          _advance(CreateStep.when);
        case CreateStep.when:
          await _saveBasics();
          await _saveDetails(
            createBasicsPatch(state.draft, state.format, includeWhere: true),
          );
          _advance(CreateStep.tickets);
        case CreateStep.tickets:
          await _saveTickets();
          _advance(CreateStep.plan);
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

  void _advance(CreateStep step) {
    if (ref.mounted) state = state.copyWith(step: step);
  }

  Set<CreateProblem> _problems(CreateStep step) {
    final draft = state.draft;
    return switch (step) {
      CreateStep.basics => {
        if ((draft.name ?? '').trim().isEmpty) CreateProblem.name,
        if (state.format == null) CreateProblem.format,
      },
      CreateStep.when => {
        if (draft.eventLocalDate == null) CreateProblem.date,
        if (draft.eventLocalStartTime == null) CreateProblem.start,
        if (_startHasPassed(draft)) CreateProblem.schedule,
      },
      CreateStep.tickets => {
        if (!draft.externalBookingMode) ...{
          if (createPriceMinor(draft.price, currencyCode: _currency) == null)
            CreateProblem.price,
          if (_sendsPolicy)
            ...editPolicyProblems(
              draft,
              savedInviteCode: args.initialSavedEventId != null,
            ),
        },
      },
      CreateStep.plan || CreateStep.share => const {},
    };
  }

  /// A resumed draft can hold a day that has gone by since. Only the day is
  /// compared: the start's hour is in the event's city, not the phone's.
  bool _startHasPassed(EventDraft draft) {
    final day = DateTime.tryParse(draft.eventLocalDate ?? '');
    final now = args.now ?? DateTime.now();
    return day != null && day.isBefore(DateTime(now.year, now.month, now.day));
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
        await _persistDraft();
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
      await _persistDraft();
      _follow(receipt.eventId);
      await _untilDetails(
        receipt.eventId,
        (s) => (s.event?.setupRevision ?? 0) >= receipt.setupRevision,
      );
    }
    // A resent first request carries what the form held then; what the host
    // changed since goes out as an update.
    final savedId = state.eventId;
    if (savedId == null) return;
    final event = ref
        .read(privateEventDetailsControllerProvider(_scope(savedId)))
        .event;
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
    await _untilDetails(
      savedId,
      (s) => (s.event?.setupRevision ?? 0) >= receipt.setupRevision,
    );
  }

  Future<void> _saveDetails(PrivateEventDetailsPatch patch) async {
    final eventId = state.eventId;
    if (eventId == null || !patch.isValid) return;
    var current = await _editableDetails(eventId);
    if (patch.eventFormat != null && !current.canEditFormat) {
      patch = createPatchWithoutFormat(patch);
      if (!patch.isValid) return;
    }
    await ref
        .read(privateEventDetailsControllerProvider(_scope(eventId)).notifier)
        .save(patch);
    current = await _untilDetails(
      eventId,
      (s) => (s.pending == null && !s.saving) || s.error != null,
    );
    if (current.error != null) throw current.error!;
  }

  /// The event once its details can be edited. A save an earlier attempt left
  /// without an answer is sent again first, exactly as it was. An older error
  /// only stops the flow while it still keeps the event from being edited.
  Future<PrivateEventDetailsState> _editableDetails(String eventId) async {
    bool settled(PrivateEventDetailsState s) =>
        s.canEdit ||
        (!s.loading &&
            !s.saving &&
            !s.uploading &&
            (s.error != null || (s.event != null && s.defaults != null)));
    var current = await _untilDetails(eventId, settled);
    if (current.pending != null) {
      await ref
          .read(privateEventDetailsControllerProvider(_scope(eventId)).notifier)
          .retryPending();
      current = await _untilDetails(eventId, settled);
    }
    if (!current.canEdit) throw current.error ?? _cannotChange;
    return current;
  }

  /// The ticket preferences, read as [_editableDetails] reads the details.
  Future<EventPreferencesEditorState> _editablePreferences(
    String eventId,
  ) async {
    bool settled(EventPreferencesEditorState s) =>
        s.canEdit ||
        (!s.loading &&
            !s.saving &&
            !s.previewing &&
            (s.error != null || (s.event != null && s.defaults != null)));
    var current = await _untilPreferences(eventId, settled);
    if (current.hasPending) {
      await ref
          .read(
            privateEventPreferencesControllerProvider(_scope(eventId)).notifier,
          )
          .retryPending();
      current = await _untilPreferences(eventId, settled);
    }
    if (!current.canEdit) throw current.error ?? _cannotChange;
    return current;
  }

  /// The event's visibility, read as [_editableDetails] reads the details.
  Future<EventPublicationState> _changeablePublication(String eventId) async {
    bool settled(EventPublicationState s) =>
        s.canChange ||
        (!s.loading && !s.saving && (s.error != null || s.event != null));
    var current = await _untilPublication(eventId, settled);
    if (current.pending != null) {
      await ref
          .read(eventPublicationControllerProvider(_scope(eventId)).notifier)
          .retry();
      current = await _untilPublication(eventId, settled);
    }
    if (!current.canChange) throw current.error ?? _cannotChange;
    return current;
  }

  static final _cannotChange = StateError('This event cannot be changed now.');

  Future<void> _saveTickets() async {
    final draft = state.draft;
    // Without the saved policy a rebuilt one would reset what it holds.
    if (policyTouched && _savedPolicyError != null) throw _savedPolicyError!;
    await _saveExternalBooking(draft);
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
    var current = await _editablePreferences(eventId);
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
          privateEventPreferencesControllerProvider(_scope(eventId)).notifier,
        )
        .save(
          createTicketIntents(
            intents,
            preset: preset,
            booking: booking,
            waitlist: state.waitlist,
          ),
        );
    current = await _untilPreferences(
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

  /// Selling elsewhere saves the booking page on the event; selling on Catch
  /// again clears a saved one.
  Future<void> _saveExternalBooking(EventDraft draft) async {
    final eventId = state.eventId;
    if (eventId == null) return;
    final url = (draft.externalEventUrl ?? '').trim();
    if (draft.externalBookingMode) {
      final booking = PrivateEventExternalBooking.forUrl(url);
      if (!booking.isValid) return;
      await _saveDetails(
        PrivateEventDetailsPatch(externalBooking: EventSetupValue.set(booking)),
      );
      return;
    }
    final saved = ref
        .read(privateEventDetailsControllerProvider(_scope(eventId)))
        .event
        ?.eventSettings
        .externalBookingUrl;
    if (saved != null) {
      await _saveDetails(
        const PrivateEventDetailsPatch(
          externalBooking: EventSetupValue.clear(),
        ),
      );
    }
  }

  Future<void> _publish() async {
    final eventId = state.eventId;
    if (eventId == null) return;
    // A Publish whose answer was lost may already have gone through.
    var current = await _changeablePublication(eventId);
    if (current.event?.publicationState != 'published') {
      await _saveDetails(
        PrivateEventDetailsPatch(
          itinerary: state.draft.itinerary.isEmpty
              ? null
              : state.draft.itinerary,
          planVisibleToGuests: state.planVisible,
        ),
      );
      await _createSeries();
      current = await _changeablePublication(eventId);
      if (!current.canPublish) return;
      await ref
          .read(eventPublicationControllerProvider(_scope(eventId)).notifier)
          .changeTo('published');
      current = await _untilPublication(
        eventId,
        (s) => s.event?.publicationState == 'published' || s.error != null,
      );
      if (current.error != null) throw current.error!;
    }
    if (!ref.mounted) return;
    state = state.copyWith(published: true, step: CreateStep.share);
    unawaited(_deleteDraft());
  }

  Future<void> addPhotos() async {
    final eventId = state.eventId;
    if (eventId == null || !state.canAddPhotos) return;
    state = state.copyWith(clearError: true);
    final scope = _scope(eventId);
    await ref
        .read(privateEventDetailsControllerProvider(scope).notifier)
        .addPhotos();
    if (!ref.mounted) return;
    state = state.copyWith(
      error: ref.read(privateEventDetailsControllerProvider(scope)).error,
    );
  }

  // ---- the setup views ----

  void _follow(String eventId) {
    if (!ref.mounted || _subscriptions.isNotEmpty) return;
    final scope = _scope(eventId);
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
    if (event != null && !_hydrated) {
      _hydrated = true;
      draft = createDraftFromSaved(draft, event);
    }
    _detailsLoading = event == null && details.error == null && !_hydrated;
    state = state.copyWith(
      draft: draft,
      loadingSaved: _detailsLoading || !_savedPolicyRead,
      canAddPhotos: details.canAddPhotos,
      uploadingPhotos: details.uploading,
      photoUrls: [
        for (final photo in event?.eventDetails.eventPhotos ?? const <Never>[])
          photo.url,
      ],
      published: event?.publicationState == 'published',
    );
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
    if (booking is String || waitlist is bool) {
      state = state.copyWith(
        approveEach: booking is String ? booking == 'askFirst' : null,
        waitlist: waitlist is bool ? waitlist : null,
      );
    }
  }

  /// The first details state of [eventId] that [ready] accepts.
  Future<PrivateEventDetailsState> _untilDetails(
    String eventId,
    bool Function(PrivateEventDetailsState) ready,
  ) => _until(
    (listener) => ref.listen(
      privateEventDetailsControllerProvider(_scope(eventId)),
      listener,
      fireImmediately: true,
    ),
    ready,
  );

  /// The first preferences state of [eventId] that [ready] accepts.
  Future<EventPreferencesEditorState> _untilPreferences(
    String eventId,
    bool Function(EventPreferencesEditorState) ready,
  ) => _until(
    (listener) => ref.listen(
      privateEventPreferencesControllerProvider(_scope(eventId)),
      listener,
      fireImmediately: true,
    ),
    ready,
  );

  /// The first publication state of [eventId] that [ready] accepts.
  Future<EventPublicationState> _untilPublication(
    String eventId,
    bool Function(EventPublicationState) ready,
  ) => _until(
    (listener) => ref.listen(
      eventPublicationControllerProvider(_scope(eventId)),
      listener,
      fireImmediately: true,
    ),
    ready,
  );

  /// The first value that [ready] accepts from the subscription [listen]
  /// opens; it closes once answered.
  Future<T> _until<T>(
    ProviderSubscription<T> Function(void Function(T?, T) listener) listen,
    bool Function(T) ready,
  ) {
    final done = Completer<T>();
    ProviderSubscription<T>? subscription;
    subscription = listen((_, next) {
      if (!done.isCompleted && ready(next)) done.complete(next);
    });
    // Close once answered; the first value may already have answered.
    unawaited(done.future.whenComplete(() => subscription?.close()));
    return done.future;
  }
}
