import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_edit_handlers.dart';
import 'package:catch_host_app/create/create_editor_screen.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_plan_body.dart';
import 'package:catch_host_app/create/edit/widgets/edit_event_review_sheet.dart';
import 'package:catch_host_app/create/edit_event_body.dart';
import 'package:catch_host_app/create/edit_event_controller.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/widgets/create_calendar_sheet.dart';
import 'package:catch_host_app/create/widgets/create_plan_step_sheet.dart';
import 'package:catch_host_app/create/widgets/event_photo_sheet.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/location_picker_screen.dart'
    show LocationPickerResult, LocationPickerScreen;
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_platform/errors/refusal_reason.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Editing a saved event with the create editor: the four steps' forms on
/// one page on a phone, the step list, form and preview on an expanded
/// window. What the host changes is kept on this phone, and guests see it
/// once they review it and publish.
///
/// It owns the session's [editEventControllerProvider], the pickers and the
/// sheets; Publish sends the update, shows Event updated and closes.
class EditEventScreen extends ConsumerStatefulWidget {
  const EditEventScreen({
    super.key,
    required this.organizer,
    required this.event,
    this.kept,
    this.now,
    this.enableNetworkTiles = true,
  });

  final Organizer organizer;
  final Event event;

  /// Changes this phone kept from last time.
  final EventEdit? kept;

  /// A fixed clock for previews and tests.
  final DateTime Function()? now;

  /// False draws the maps' no-network fallback (previews and captures).
  final bool enableNetworkTiles;

  @override
  ConsumerState<EditEventScreen> createState() => _EditEventScreenState();
}

class _EditEventScreenState extends ConsumerState<EditEventScreen> {
  late final EditEventArgs _args = EditEventArgs(
    organizer: widget.organizer,
    event: widget.event,
    kept: widget.kept,
    now: widget.now,
  );
  CreateCalendar? _calendar;
  DateTime? _calendarPick;
  EventItineraryItem? _editing;
  bool _editingNew = false;

  /// The changes were published or thrown away, so none are kept.
  bool _settled = false;

  EditEventController get _controller =>
      ref.read(editEventControllerProvider(_args).notifier);

  DateTime get _today =>
      DateUtils.dateOnly(widget.now?.call() ?? DateTime.now());

  @override
  Widget build(BuildContext context) {
    final mutation = ref.watch(
      HostEventBookingController.updateHostedEventMutation,
    );
    // The update command's own pending and error states.
    final state = ref
        .watch(editEventControllerProvider(_args))
        .copyWith(
          working: mutation.isPending,
          error: mutation.hasError ? (mutation as MutationError).error : null,
        );
    final changed = state.edit?.changed.length ?? 0;
    final today = _today;
    final handlers = _handlers(state);
    final edit = _editHandlers(state);
    final Widget? overlay = switch (_editing) {
      final step? => CreatePlanStepSheet(
        step: step,
        isNew: _editingNew,
        onPickPlace: (draft) => unawaited(_pickPlaceForStep(draft)),
        showRouteDistance:
            (state.draft.routePlan?['path'] as List?)?.isNotEmpty ?? false,
        onDone: (step) {
          _controller.putStep(step);
          setState(() => _editing = null);
        },
        onRemove: () {
          _controller.removeStep(step.id);
          setState(() => _editing = null);
        },
      ),
      null when _calendar != null => CreateCalendarSheet(
        picks: _calendar!,
        draft: state.draft,
        today: today,
        value: _calendarPick,
        marked: _marked(today),
        // An edit picks a date at most a year out, as it always has.
        last: today.add(BusinessRules.eventEditDatePickerWindow),
        onChanged: (day) => setState(() => _calendarPick = day),
        onUse: () {
          if (_calendarPick case final pick?) {
            switch (_calendar!) {
              case CreateCalendar.date:
                _controller.setDate(pick);
              case CreateCalendar.endDate:
                _controller.setEndDate(pick);
            }
          }
          setState(() => _calendar = null);
        },
      ),
      null => null,
    };
    return PopScope(
      canPop: !state.working && overlay == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          if (!_settled && (state.edit?.changed.isNotEmpty ?? false)) {
            unawaited(_controller.keepNow());
            showCatchNotice(context, context.l10n.hostEditKept);
          }
          return;
        }
        if (overlay == null) return;
        setState(() {
          _calendar = null;
          _editing = null;
        });
      },
      child: CatchRoot(
        child: Builder(
          builder: (context) {
            final expanded =
                CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
            if (expanded) {
              return CreateEditorScreen(
                state: state,
                handlers: handlers,
                today: today,
                stillToSet: const <String>[],
                overlay: overlay,
                edit: edit,
                header: EditEventScopeNotice(state: state),
              );
            }
            return CatchScreen(
              key: const ValueKey<String>('edit-event'),
              topBar: CatchTopBar(
                variant: CatchTopBarVariant.tool,
                back: CatchTopBarBack(
                  label: context.l10n.hostEventsBack,
                  onPressed: state.working ? null : handlers.onBack,
                ),
                title: context.l10n.hostsEditHostedEventScreenTitleEditEvent,
                kicker: widget.event.name,
                action: changed == 0
                    ? null
                    : CatchTopBarAction(
                        label: context.l10n.hostEditDiscard,
                        onPressed: state.working ? null : edit.onDiscard,
                      ),
              ),
              body: CatchPageBody(
                child: EditEventBody(
                  state: state,
                  handlers: handlers,
                  edit: edit,
                  today: today,
                  enableNetworkTiles: widget.enableNetworkTiles,
                ),
              ),
              dock: CatchDock(
                placement: CatchDockPlacement.bar,
                header: changed == 0
                    ? null
                    : CatchText(
                        context.l10n.hostEditWaiting,
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
                primary: CatchDockAction(
                  key: const ValueKey<String>('edit-event-review'),
                  label: context.l10n.hostEditReview(count: changed),
                  loading: state.working,
                  onPressed:
                      changed > 0 && state.canChange && !state.uploadingPhotos
                      ? edit.onSave
                      : null,
                ),
              ),
              overlay: overlay,
            );
          },
        ),
      ),
    );
  }

  CreateHandlers _handlers(CreateFlowState state) {
    final controller = _controller;
    void ignore([Object? _]) {}
    return CreateHandlers(
      onBack: () {
        if (!state.working) Navigator.of(context).maybePop();
      },
      onNext: () => unawaited(_review()),
      onFinishLater: ignore,
      onStep: controller.goTo,
      onName: (value) => controller.edit((d) => d.copyWith(name: value)),
      // A saved event keeps its format and where it sells.
      onFormat: ignore,
      onDescription: (value) =>
          controller.edit((d) => d.copyWith(description: value)),
      onDistance: (value) =>
          controller.edit((d) => d.copyWith(distance: value.trim())),
      onPace: (value) => controller.edit((d) => d.copyWith(paceName: value)),
      onAddPhoto: () => unawaited(_sendPhotos(controller.addPhotos)),
      onPhoto: (url) => unawaited(_photoOptions(state, url)),
      onRetryPhotos: () => unawaited(_sendPhotos(controller.retryPhotos)),
      onDate: controller.setDate,
      onPickDate: () => setState(() {
        _calendarPick = DateTime.tryParse(state.draft.eventLocalDate ?? '');
        _calendar = CreateCalendar.date;
      }),
      onStart: () => unawaited(_pickStart(state)),
      onEnd: () => unawaited(_pickEnd(state)),
      onMultiDay: controller.setMultiDay,
      onEndDate: () => setState(() {
        _calendarPick = createEndDates(state.draft)?.now;
        _calendar = CreateCalendar.endDate;
      }),
      onPlace: () => unawaited(_pickPlace(state)),
      onDirections: (value) =>
          controller.edit((d) => d.copyWith(locationDetails: value)),
      onSellElsewhere: ignore,
      onPrice: (value) => controller.edit((d) => d.copyWith(price: value)),
      onPlaces: (value) =>
          controller.edit((d) => d.copyWith(capacity: '$value')),
      policy: controller.policyHandlers,
      onIncluded: (value) =>
          controller.edit((d) => d.copyWith(included: value)),
      onAccessibility: (value) =>
          controller.edit((d) => d.copyWith(accessibility: value)),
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
        final last = state.draft.itinerary.lastOrNull;
        _editing = EventItineraryItem(
          id: 'step-${DateTime.now().microsecondsSinceEpoch}',
          kind: EventItineraryKind.activity,
          offsetMinutes: last == null
              ? 0
              : last.offsetMinutes + (last.durationMinutes ?? 0),
          durationMinutes: 30,
          title: context.l10n.hostCreateNewStep,
        );
        _editingNew = true;
      }),
      onCopyLink: ignore,
      onPrint: ignore,
      onShareStory: ignore,
      onShareWhatsApp: ignore,
      onDone: ignore,
    );
  }

  CreateEditHandlers _editHandlers(CreateFlowState state) {
    final controller = _controller;
    return CreateEditHandlers(
      onSave: () => unawaited(_review()),
      onDiscard: () => unawaited(_discard()),
      onPlaceName: (value) =>
          controller.edit((d) => d.copyWith(meetingPoint: value)),
      onRoutePlan: controller.setRoutePlan,
      onWomenLed: (value) =>
          controller.edit((d) => d.copyWith(womenLed: value)),
    );
  }

  /// A failure is said once; the photos it left wait under the others with
  /// Retry.
  Future<void> _sendPhotos(Future<void> Function() send) async {
    try {
      await send();
    } on Object catch (error) {
      if (!mounted) return;
      // The line under the photos already says what is missing.
      final said = ref.read(editEventControllerProvider(_args)).photosNotAdded;
      if (said > 0 && refusalReason(error) == null) return;
      showCatchNoticeError(context, error);
    }
  }

  Future<void> _photoOptions(CreateFlowState state, String url) async {
    final action = await showEventPhotoSheet(
      context,
      index: state.photoUrls.indexOf(url),
      count: state.photoUrls.length,
    );
    if (action != null && mounted) _controller.changePhoto(url, action);
  }

  /// Shows every change beside what guests see, and publishes on their word.
  Future<void> _review() async {
    final mutation = HostEventBookingController.updateHostedEventMutation;
    if (ref.read(mutation).isPending) return;
    final request = _controller.checkedRequest();
    if (request == null) return;
    final event = widget.event;
    final publish = await showCatchBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => EditEventReviewSheet(
        edit: _controller.editToKeep,
        currencyCode: event.currency,
        booked: event.signedUpCount,
        waiting: event.waitlistCount,
        onPublish: () => Navigator.of(sheetContext).pop(true),
        onNotYet: () => Navigator.of(sheetContext).pop(false),
      ),
    );
    if (publish != true || !mounted) return;
    await _publish(request);
  }

  /// Throws every change away, once they are sure.
  Future<void> _discard() async {
    final l10n = context.l10n;
    final sure = await showConfirmDangerDialog(
      context: context,
      title: l10n.hostEditDiscardTitle,
      message: l10n.hostEditDiscardBody,
      confirmLabel: l10n.hostEditDiscardConfirm,
    );
    if (sure != true || !mounted) return;
    _settled = true;
    await _controller.dropEdit();
    if (mounted) await Navigator.of(context).maybePop();
  }

  Future<void> _publish(EditEventSaveRequest request) async {
    final mutation = HostEventBookingController.updateHostedEventMutation;
    try {
      await mutation.run(
        ref,
        (tx) => tx
            .get(hostEventBookingControllerProvider.notifier)
            .updateHostedEvent(
              event: request.nextEvent,
              includePolicy: request.includePolicy,
              inviteCode: request.inviteCode,
              womenLedChanged: request.womenLedChanged,
            ),
      );
    } on Object {
      // The error shows under the scope notice from the mutation state.
      return;
    }
    if (!mounted) return;
    _settled = true;
    await _controller.dropEdit();
    if (!mounted) return;
    showCatchNotice(context, context.l10n.hostsEventEditUpdated);
    await Navigator.of(context).maybePop();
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
        if (event.id != widget.event.id) DateUtils.dateOnly(event.startTime),
    ];
  }

  Future<void> _pickStart(CreateFlowState state) async {
    final minutes = createMinutesOf(state.draft.eventLocalStartTime);
    final time = await showCatchTimePicker(
      copy: catchTimePickerCopy(context.l10n),
      context: context,
      initialTime: minutes == null
          ? const TimeOfDay(hour: 19, minute: 30)
          : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      title: context.l10n.hostCreateStarts,
    );
    if (time != null && mounted) _controller.setStart(time.hour, time.minute);
  }

  Future<void> _pickEnd(CreateFlowState state) async {
    final start = createMinutesOf(state.draft.eventLocalStartTime);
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

  /// The map picker, opening on [current] or else the organizer's city.
  Future<LocationPickerResult?> _pickOnMap({
    LocationCoordinate? current,
    String? label,
  }) {
    final city = defaultCityOptions
        .where(
          (option) => option.effectiveCityId == widget.organizer.locationCityId,
        )
        .firstOrNull;
    final draft = ref.read(editEventControllerProvider(_args)).draft;
    final lat = draft.startingPointLat;
    final lng = draft.startingPointLng;
    return Navigator.of(context).push<LocationPickerResult>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          countryIsoCode: city?.countryIsoCode,
          initialLocation: current,
          initialCenter:
              current ??
              (lat == null || lng == null
                  ? null
                  : LocationCoordinate(lat, lng)) ??
              (city == null
                  ? null
                  : LocationCoordinate(city.latitude, city.longitude)),
          initialLabel: label,
          loadMapTiles: widget.enableNetworkTiles,
        ),
        fullscreenDialog: true,
      ),
    );
  }

  Future<void> _pickPlace(CreateFlowState state) async {
    final draft = state.draft;
    final lat = draft.startingPointLat;
    final lng = draft.startingPointLng;
    final result = await _pickOnMap(
      current: lat == null || lng == null ? null : LocationCoordinate(lat, lng),
      label: draft.meetingPoint,
    );
    if (result == null || !mounted) return;
    _controller.setPlace(
      EventMeetingLocation(
        name: (result.displayName ?? '').trim(),
        address: result.address,
        placeId: result.placeId,
        latitude: result.coordinate.latitude,
        longitude: result.coordinate.longitude,
      ),
    );
  }

  /// Picks [draft]'s own place and hands the step back to the open sheet.
  Future<void> _pickPlaceForStep(EventItineraryItem draft) async {
    final picked = await _pickStepPlace(draft.location);
    if (picked == null || !mounted || _editing?.id != draft.id) return;
    setState(() => _editing = draft.copyWith(location: picked));
  }

  Future<EventMeetingLocation?> _pickStepPlace(
    EventMeetingLocation? current,
  ) async {
    final result = await _pickOnMap(
      current: current == null
          ? null
          : LocationCoordinate(current.latitude, current.longitude),
      label: current?.name,
    );
    if (result == null || !mounted) return null;
    return EventMeetingLocation(
      name:
          result.displayName ??
          current?.name ??
          context.l10n.eventsMapPinTileTitlePinnedLocation,
      address: result.address,
      placeId: result.placeId,
      latitude: result.coordinate.latitude,
      longitude: result.coordinate.longitude,
    ).normalized();
  }
}
