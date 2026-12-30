import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/create/create_basics_screen.dart';
import 'package:catch_host_app/create/create_controller.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_editor_screen.dart';
import 'package:catch_host_app/create/create_event_prefill.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_plan_body.dart';
import 'package:catch_host_app/create/create_plan_screen.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_host_app/create/create_saved_places.dart';
import 'package:catch_host_app/create/create_share_screen.dart';
import 'package:catch_host_app/create/create_tickets_screen.dart';
import 'package:catch_host_app/create/create_when_screen.dart';
import 'package:catch_host_app/create/private_event_draft_restore.dart';
import 'package:catch_host_app/create/saved_venue_controller.dart';
import 'package:catch_host_app/create/widgets/create_calendar_sheet.dart';
import 'package:catch_host_app/create/widgets/create_plan_step_sheet.dart';
import 'package:catch_host_app/create/widgets/create_saved_places_sheet.dart';
import 'package:catch_host_app/create/widgets/event_photo_sheet.dart';
import 'package:catch_host_app/create/widgets/host_draft_exit_dialog.dart';
import 'package:catch_host_app/events/location_picker_screen.dart'
    show LocationPickerResult, LocationPickerScreen;
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Creating an event: four steps and the share screen on a phone, one
/// editor with the step list and the live preview on an expanded window.
///
/// It owns the session's [createControllerProvider], the pickers, the
/// sheets, sharing and navigation; the step screens and bodies only take
/// values and callbacks. The host's other events (the calendar's marked
/// days) come from the organizer's events listener.
class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({
    super.key,
    required this.organizer,
    required this.userId,
    this.initialDraft,
    this.initialPrefill,
    this.initialSavedEventId,
    this.externalBookingMode = false,
    this.onSaved,
    this.now,
  });

  final Organizer organizer;
  final String userId;
  final EventDraft? initialDraft;
  final CreateEventPrefill? initialPrefill;
  final String? initialSavedEventId;
  final bool externalBookingMode;

  /// Called with the event id once the create command has a receipt, for a
  /// caller that only needs the event to exist (a response to answer).
  final ValueChanged<String>? onSaved;

  /// A fixed clock for previews and tests.
  final DateTime? now;

  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  late final CreateFlowArgs _args = CreateFlowArgs(
    organizer: widget.organizer,
    userId: widget.userId,
    initialDraft: widget.initialDraft,
    initialPrefill: widget.initialPrefill,
    initialSavedEventId: widget.initialSavedEventId,
    externalBookingMode: widget.externalBookingMode,
    now: widget.now,
  );
  bool _calendarOpen = false;
  DateTime? _calendarPick;
  EventItineraryItem? _editing;
  bool _editingNew = false;
  bool _leaving = false;

  CreateController get _controller =>
      ref.read(createControllerProvider(_args).notifier);

  DateTime get _today => DateUtils.dateOnly(widget.now ?? DateTime.now());

  @override
  Widget build(BuildContext context) {
    final provider = createControllerProvider(_args);
    ref.listen(provider.select((s) => s.error), (_, error) {
      if (error != null && mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.event,
        );
      }
    });
    ref.listen(provider.select((s) => s.publishRefused), (_, refused) {
      if (refused && mounted) {
        showCatchNotice(
          context,
          context.l10n.hostCreatePublishRefused,
          tone: CatchNoticeTone.danger,
        );
      }
    });
    ref.listen(provider.select((s) => s.eventId), (previous, eventId) {
      if (previous == null && eventId != null) widget.onSaved?.call(eventId);
    });
    // The fee note on the tickets step names this organizer's own free
    // days. Only the owner can read them.
    final organizer = widget.organizer;
    // While the record is being read, or if it cannot be read, the note
    // falls back to its plain fee sentence: no trial is claimed.
    final trial = organizer.isOwnedBy(widget.userId)
        ? catchAsyncStateFromAsyncValue(
            ref.watch(hostOrganizerBillingStatusProvider(organizer.id)),
          ).value?.trial
        : null;
    final state = _withSavedPlaces(ref.watch(provider).copyWith(trial: trial));
    final today = _today;
    final handlers = _handlers(state);
    final Widget? overlay = switch (state.step) {
      CreateStep.when when _calendarOpen => CreateCalendarSheet(
        today: today,
        value: _calendarPick,
        marked: _marked(today),
        onChanged: (day) => setState(() => _calendarPick = day),
        onUse: () {
          final pick = _calendarPick;
          if (pick != null) _controller.setDate(pick);
          setState(() => _calendarOpen = false);
        },
      ),
      CreateStep.plan when _editing != null => CreatePlanStepSheet(
        step: _editing!,
        isNew: _editingNew,
        onDone: (step) {
          _controller.putStep(step);
          setState(() => _editing = null);
        },
        onRemove: () {
          _controller.removeStep(_editing!.id);
          setState(() => _editing = null);
        },
      ),
      _ => null,
    };
    final hasOverlay = overlay != null;
    return PopScope(
      canPop: _leaving || state.published,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (hasOverlay) {
          setState(() {
            _calendarOpen = false;
            _editing = null;
          });
          return;
        }
        handlers.onBack();
      },
      child: CatchRoot(
        child: Builder(
          builder: (context) {
            if (state.loadingSaved) {
              return CatchScreen(
                topBar: CatchTopBar(
                  variant: CatchTopBarVariant.step,
                  title: context.l10n.hostCreateNewEvent,
                  back: CatchTopBarBack(
                    label: context.l10n.hostCreateClose,
                    close: true,
                    onPressed: handlers.onBack,
                  ),
                ),
                body: const CatchPageBody.screen(
                  child: CatchSkeleton.page(CatchSkeletonBlock.form),
                ),
              );
            }
            if (state.step == CreateStep.share) {
              return CreateShareScreen(
                state: state,
                handlers: handlers,
                link: _link(state),
              );
            }
            final expanded =
                CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
            if (expanded) {
              return CreateEditorScreen(
                state: state,
                handlers: handlers,
                today: today,
                stillToSet: _stillToSet(context, state),
                overlay: overlay,
              );
            }
            return switch (state.step) {
              CreateStep.basics => CreateBasicsScreen(
                state: state,
                handlers: handlers,
              ),
              CreateStep.when => CreateWhenScreen(
                state: state,
                handlers: handlers,
                today: today,
                calendarSheet: overlay,
              ),
              CreateStep.tickets => CreateTicketsScreen(
                state: state,
                handlers: handlers,
              ),
              CreateStep.plan || CreateStep.share => CreatePlanScreen(
                state: state,
                handlers: handlers,
                stepSheet: overlay,
              ),
            };
          },
        ),
      ),
    );
  }

  /// The where step's saved places. Nothing is offered while they are read,
  /// or when they cannot be: the map picker works without them.
  CreateFlowState _withSavedPlaces(CreateFlowState state) {
    if (state.step != CreateStep.when) return state;
    final saving = ref.watch(SavedVenueController.saveMutation);
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        SavedVenueController.saveMutation,
        SavedVenueController.archiveMutation,
      ],
    );
    final venues = catchAsyncStateFromAsyncValue(
      ref.watch(watchOrganizerEventVenuesProvider(widget.organizer.id)),
    ).value;
    return state.copyWith(
      hasSavedPlaces: venues?.isNotEmpty ?? false,
      placeSave: createPlaceSave(
        place: createDraftPlace(state.draft),
        venues: venues,
        saving: saving.isPending,
        justSaved: switch (saving) {
          MutationSuccess(:final value) => value,
          _ => null,
        },
      ),
    );
  }

  CreateHandlers _handlers(CreateFlowState state) {
    final controller = _controller;
    return CreateHandlers(
      onBack: () => unawaited(_back(state)),
      onNext: () => unawaited(controller.next()),
      onSaveDraft: () => unawaited(_saveDraft()),
      onStep: controller.goTo,
      onName: (value) => controller.edit((d) => d.copyWith(name: value)),
      onFormat: controller.setFormat,
      onKindName: (value) =>
          controller.edit((d) => d.copyWith(customActivityLabel: value)),
      onRunStyle: controller.setRunStyle,
      onResult: (value) =>
          controller.edit((d) => d.copyWith(unitOutcome: value.name)),
      onDescription: (value) =>
          controller.edit((d) => d.copyWith(description: value)),
      onDistance: (value) =>
          controller.edit((d) => d.copyWith(distance: value.trim())),
      onPace: (value) => controller.edit((d) => d.copyWith(paceName: value)),
      onAddPhoto: () => unawaited(controller.addPhotos()),
      onPhoto: (url) => unawaited(_photoOptions(state, url)),
      onRetryPhotos: () => unawaited(controller.retryPhotos()),
      onNeed: controller.openNeed,
      onDate: controller.setDate,
      onPickDate: () => setState(() {
        _calendarPick = DateTime.tryParse(state.draft.eventLocalDate ?? '');
        _calendarOpen = true;
      }),
      onStart: () => unawaited(_pickStart(state)),
      onEnd: () => unawaited(_pickEnd(state)),
      onEndDate: () => unawaited(_pickEndDate(state)),
      onPlace: () => unawaited(_pickPlace(state)),
      onSavedPlaces: () => unawaited(_chooseSavedPlace()),
      onSavePlace: () => unawaited(_savePlace(state)),
      onDirections: (value) =>
          controller.edit((d) => d.copyWith(locationDetails: value)),
      onSellElsewhere: (value) =>
          controller.edit((d) => d.copyWith(externalBookingMode: value)),
      onPrice: (value) => controller.edit((d) => d.copyWith(price: value)),
      onPlaces: (value) =>
          controller.edit((d) => d.copyWith(capacity: '$value')),
      policy: controller.policyHandlers,
      onIncluded: (value) =>
          controller.edit((d) => d.copyWith(included: value)),
      onAccessibility: (value) =>
          controller.edit((d) => d.copyWith(accessibility: value)),
      onWaitlist: controller.setWaitlist,
      onApproveEach: controller.setApproveEach,
      onPlanVisible: controller.setPlanVisible,
      onRepeat: controller.setRepeatWeekly,
      onBookingLink: (value) =>
          controller.edit((d) => d.copyWith(externalEventUrl: value.trim())),
      onTemplate: () => controller.useTemplate(
        createPlanTemplate(
          context.l10n,
          state.format ?? CreateFormat.other,
          state.draft.durationMinutes,
        ),
      ),
      onBlank: () => controller.useTemplate(const []),
      onEditStep: (step) => setState(() {
        _editing = step;
        _editingNew = false;
      }),
      onAddStep: () => setState(() {
        _editing = EventItineraryItem(
          id: newPrivateEventRequestId().substring(0, 12),
          kind: EventItineraryKind.activity,
          offsetMinutes: 0,
          durationMinutes: 30,
          title: context.l10n.hostCreateNewStep,
        );
        _editingNew = true;
      }),
      onCopyLink: () => unawaited(_copyLink(state)),
      onPrint: () => unawaited(_shareLink(state)),
      onShareStory: () => unawaited(_shareLink(state)),
      onShareWhatsApp: () => unawaited(_shareLink(state)),
      onDone: () => context.goNamed(Routes.hostTodayScreen.name),
    );
  }

  /// The days that already have an event, dotted on the calendar once read.
  List<DateTime> _marked(DateTime today) {
    final events = catchAsyncStateFromAsyncValue(
      ref.watch(
        watchActiveEventsForOrganizerProvider(
          ActiveOrganizerEventsQuery(
            organizerId: widget.organizer.id,
            day: today,
          ),
        ),
      ),
    ).value;
    return [
      for (final event in events ?? const <Event>[])
        DateUtils.dateOnly(event.startTime),
    ];
  }

  List<String> _stillToSet(BuildContext context, CreateFlowState state) => [
    for (final need in createNeeds(state)) createNeedLabel(context.l10n, need),
  ];

  String _link(CreateFlowState state) {
    final eventId = state.eventId;
    if (eventId == null) return '';
    return AppDeepLinks.event(eventId: eventId).toString();
  }

  Future<void> _copyLink(CreateFlowState state) async {
    await ref.read(clipboardControllerProvider).copyText(_link(state));
    if (!mounted) return;
    ref
        .read(catchNoticeControllerProvider.notifier)
        .show(
          CatchNoticeData(
            id: 'create-link-copied',
            title: context.l10n.hostCreateLinkCopied,
            tone: CatchNoticeTone.success,
          ),
        );
  }

  Future<void> _shareLink(CreateFlowState state) =>
      ref.read(externalShareControllerProvider).shareText(text: _link(state));

  Future<void> _saveDraft() async {
    await _controller.saveDraft();
    if (!mounted || ref.read(createControllerProvider(_args)).error != null) {
      return;
    }
    _saidDraftSaved();
  }

  /// A draft holds no pictures, so photos the event does not have yet are
  /// named rather than lost without a word.
  void _saidDraftSaved() {
    final photosLeft = ref
        .read(createControllerProvider(_args))
        .pickedPhotos
        .isNotEmpty;
    ref
        .read(catchNoticeControllerProvider.notifier)
        .show(
          CatchNoticeData(
            id: 'create-draft-saved',
            title: photosLeft
                ? context.l10n.hostCreateDraftSavedNoPhotos
                : context.l10n.hostCreateDraftSaved,
            tone: photosLeft
                ? CatchNoticeTone.neutral
                : CatchNoticeTone.success,
          ),
        );
  }

  Future<void> _back(CreateFlowState state) async {
    if (_controller.back()) return;
    final draft = state.draft;
    final touched =
        state.eventId == null &&
        ((draft.name ?? '').trim().isNotEmpty ||
            draft.eventLocalDate != null ||
            draft.activityKind != null ||
            state.pickedPhotos.isNotEmpty);
    if (touched) {
      final decision = await showHostDraftExitDialog(context);
      if (!mounted) return;
      switch (decision) {
        case null || HostDraftExitDecision.keepEditing:
          return;
        case HostDraftExitDecision.discardAndExit:
          break;
        case HostDraftExitDecision.saveDraftAndExit:
          await _controller.saveDraft();
          if (!mounted) return;
          if (state.pickedPhotos.isNotEmpty) _saidDraftSaved();
      }
    }
    if (_leaving) return;
    setState(() => _leaving = true);
    // Pop once the scope that allows it has rebuilt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  Future<void> _pickStart(CreateFlowState state) async {
    final parts = state.draft.eventLocalStartTime?.split(':');
    final time = await showCatchTimePicker(
      copy: catchTimePickerCopy(context.l10n),
      context: context,
      initialTime: parts == null
          ? const TimeOfDay(hour: 19, minute: 30)
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
      title: context.l10n.hostCreateStarts,
    );
    if (time != null && mounted) _controller.setStart(time.hour, time.minute);
  }

  Future<void> _pickEnd(CreateFlowState state) async {
    final start = createMinutes(state.draft.eventLocalStartTime);
    if (start == null) return;
    final end = (start + state.draft.durationMinutes) % (24 * 60);
    final time = await showCatchTimePicker(
      copy: catchTimePickerCopy(context.l10n),
      context: context,
      initialTime: TimeOfDay(hour: end ~/ 60, minute: end % 60),
      title: context.l10n.hostCreateEnds,
    );
    if (time != null && mounted) _controller.setEnd(time.hour, time.minute);
  }

  Future<void> _pickEndDate(CreateFlowState state) async {
    final ends = createEndDates(state.draft);
    if (ends == null) return;
    final date = await showCatchDatePicker(
      copy: catchDatePickerCopy(context.l10n),
      context: context,
      initialDate: ends.now,
      firstDate: ends.first,
      lastDate: ends.last,
      title: context.l10n.hostCreateEnds,
    );
    if (date != null && mounted) _controller.setEndDate(date);
  }

  Future<void> _photoOptions(CreateFlowState state, String id) async {
    // A picked photo moves among the picked ones, the event's among its own.
    final own = state.photoUrls.indexOf(id);
    final action = await showEventPhotoSheet(
      context,
      index: own != -1
          ? own
          : state.pickedPhotos.indexWhere((photo) => photo.id == id),
      count: own != -1 ? state.photoUrls.length : state.pickedPhotos.length,
    );
    if (action != null && mounted) await _controller.changePhoto(id, action);
  }

  /// Chooses from the saved places as they are now: a removed one leaves the
  /// open sheet, and the sheet closes after the last.
  Future<void> _chooseSavedPlace() async {
    final provider = watchOrganizerEventVenuesProvider(widget.organizer.id);
    final venue = await showCatchBottomSheet<OrganizerEventVenue>(
      context: context,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          ref.listen(provider, (_, next) {
            final venues = catchAsyncStateFromAsyncValue(next).value;
            if (venues != null && venues.isEmpty) {
              unawaited(Navigator.of(context).maybePop());
            }
          });
          final removing = ref
              .watch(SavedVenueController.archiveMutation)
              .isPending;
          return CreateSavedPlacesSheet(
            venues:
                catchAsyncStateFromAsyncValue(ref.watch(provider)).value ??
                const [],
            onRemove: removing
                ? null
                : (venue) => unawaited(_removePlace(venue)),
          );
        },
      ),
    );
    if (venue != null && mounted) _controller.setPlace(venue.meetingLocation);
  }

  Future<void> _removePlace(OrganizerEventVenue venue) async {
    // A place just saved can be offered again once it is off the list.
    SavedVenueController.saveMutation.reset(ref);
    try {
      await SavedVenueController.archiveMutation.run(
        ref,
        (tx) => tx.get(savedVenueControllerProvider.notifier).archive(venue),
      );
    } on Object {
      // The mutation listener shows the error; the place stays listed.
    }
  }

  Future<void> _savePlace(CreateFlowState state) async {
    final place = createDraftPlace(state.draft);
    if (place == null) return;
    try {
      await SavedVenueController.saveMutation.run(
        ref,
        (tx) => tx
            .get(savedVenueControllerProvider.notifier)
            .save(organizerId: widget.organizer.id, meetingLocation: place),
      );
    } on Object {
      // The mutation listener shows the error; the place can be saved again.
    }
  }

  Future<void> _pickPlace(CreateFlowState state) async {
    final draft = state.draft;
    final city = defaultCityOptions
        .where(
          (option) => option.effectiveCityId == widget.organizer.locationCityId,
        )
        .firstOrNull;
    final lat = draft.startingPointLat;
    final lng = draft.startingPointLng;
    final result = await Navigator.of(context).push<LocationPickerResult>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          countryIsoCode: city?.countryIsoCode,
          initialLocation: lat == null || lng == null
              ? null
              : LocationCoordinate(lat, lng),
          initialCenter: city == null
              ? null
              : LocationCoordinate(city.latitude, city.longitude),
          initialLabel: draft.meetingPoint,
        ),
        fullscreenDialog: true,
      ),
    );
    if (result == null || !mounted) return;
    final name = (result.displayName ?? draft.meetingPoint ?? '').trim();
    if (name.isEmpty) return;
    _controller.setPlace(
      EventMeetingLocation(
        name: name,
        address: result.address,
        placeId: result.placeId,
        latitude: result.coordinate.latitude,
        longitude: result.coordinate.longitude,
      ),
    );
  }
}
