import 'dart:async';

import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_staff_presence_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/event_runtime_claim_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_runtime_claim_request.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_host_app/door/door_body.dart';
import 'package:catch_host_app/door/door_controller.dart';
import 'package:catch_host_app/door/door_guest_sheet.dart';
import 'package:catch_host_app/door/door_payment_controller.dart';
import 'package:catch_host_app/door/door_payment_sheet.dart';
import 'package:catch_host_app/door/door_scan_screen.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart'
    show HostManualAttendeeSheet, HostRuntimeClaimList;
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The door for tonight's event, always night: how many are in, the guests
/// by where they are, and the one action each takes; Scan a ticket and Add
/// walk-in in the dock.
///
/// It watches [doorControllerProvider], sends the door's commands through
/// [doorSessionProvider], flushes the attendance outbox when the phone comes
/// back online and opens the scanner in place. Every read behind it is a
/// listener, so nothing here refreshes after a command.
///
/// Event staff reach it through the staff work list with their grant as
/// [access]: it then hides what the grant does not allow and leaves out the
/// reads only managers may make.
class DoorScreen extends ConsumerStatefulWidget {
  const DoorScreen({
    super.key,
    required this.eventId,
    this.initialEvent,
    this.initialFilter,
    this.scanCamera,
    this.access = const DoorAccess(),
  });

  final String eventId;

  /// The event the opener already had, shown until the listener delivers.
  final Event? initialEvent;

  /// The filter to open on, such as Asked from a join-request task.
  final DoorFilter? initialFilter;

  /// Replaces the scanner's live camera in previews and tests.
  final Widget? scanCamera;

  /// What this phone may do at the door; everything unless staff.
  final DoorAccess access;

  @override
  ConsumerState<DoorScreen> createState() => _DoorScreenState();
}

class _DoorScreenState extends ConsumerState<DoorScreen> {
  var _scanning = false;
  Timer? _heartbeat;

  DoorSession get _session =>
      ref.read(doorSessionProvider(widget.eventId).notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.initialFilter case final filter?) _session.setFilter(filter);
      unawaited(_inBackground(_session.loadOutbox));
      unawaited(_session.heartbeat());
    });
    _heartbeat = Timer.periodic(
      EventStaffPresenceRepository.heartbeatInterval,
      (_) => unawaited(_session.heartbeat()),
    );
    ref.listenManual(appConnectivityProvider, (_, next) {
      final results = next.asData?.value;
      if (results != null && !connectivityResultsAreOffline(results)) {
        unawaited(_inBackground(_session.flushOutbox));
      }
    });
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    super.dispose();
  }

  /// What last did not go through, shown where it happened.
  DoorFailure? _failure;

  /// The guest whose claim review is on its way.
  String? _reviewingClaim;

  Future<void> _reviewClaim(
    EventRuntimeClaimRequest claim,
    EventRuntimeClaimDecision decision, {
    String? attendeeId,
  }) async {
    if (_reviewingClaim != null) return;
    final l10n = context.l10n;
    setState(() {
      _reviewingClaim = claim.uid;
      _failure = null;
    });
    try {
      await DoorSession.reviewClaimMutation.run(
        ref,
        (tx) => tx
            .get(doorSessionProvider(widget.eventId).notifier)
            .reviewClaim(
              uid: claim.uid,
              decision: decision,
              attendeeId: attendeeId,
            ),
      );
      if (!mounted) return;
      showCatchNotice(
        context,
        decision == EventRuntimeClaimDecision.approve
            ? l10n.hostsOperationalRosterClaimApproved
            : l10n.hostsOperationalRosterClaimRejected,
      );
    } on Object catch (error) {
      if (mounted) setState(() => _failure = (error: error, attendeeId: null));
    } finally {
      if (mounted) setState(() => _reviewingClaim = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final access = widget.access;
    final state = ref.watch(
      doorControllerProvider(widget.eventId, manage: access.manage),
    );
    if (_scanning) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _scanning = false);
        },
        child: DoorScanScreen(
          eventId: widget.eventId,
          checkedIn: state.checkedIn,
          expected: state.expected,
          camera: widget.scanCamera,
          result: state.scanned,
          onTicket: _session.scanTicket,
          onNext: _session.clearScanned,
          onUndo: () => unawaited(_undoScanned(state.scannedAttendeeId)),
          onClose: () {
            _session.clearScanned();
            setState(() => _scanning = false);
          },
        ),
      );
    }
    // Web guests waiting to be matched to a name on the list, with Approve
    // (choosing the guest) and Reject, through the existing runtime claim
    // review; none while nobody is waiting.
    final pendingClaims = access.reviewClaims
        ? catchAsyncStateFromAsyncValue(
                ref.watch(
                  watchPendingEventRuntimeClaimsProvider(widget.eventId),
                ),
              ).value ??
              const <EventRuntimeClaimRequest>[]
        : const <EventRuntimeClaimRequest>[];
    final claims = pendingClaims.isEmpty
        ? null
        : HostRuntimeClaimList(
            key: const ValueKey<String>('door-claims'),
            claims: pendingClaims,
            attendees:
                catchAsyncStateFromAsyncValue(
                  ref.watch(watchEventAttendeesProvider(widget.eventId)),
                ).value ??
                const <EventAttendee>[],
            pendingUid: _reviewingClaim,
            onApprove: (claim, attendeeId) => unawaited(
              _reviewClaim(
                claim,
                EventRuntimeClaimDecision.approve,
                attendeeId: attendeeId,
              ),
            ),
            onReject: (claim) => unawaited(
              _reviewClaim(claim, EventRuntimeClaimDecision.reject),
            ),
          );
    final event = state.event ?? widget.initialEvent;
    // Read ahead, so opening a payment never waits on the network. Only
    // managers may read it.
    if (event != null && access.manage) ref.watch(_payee(event));
    final format = event == null
        ? null
        : catchFormatForActivity(event.eventFormat.activityKind);
    final Widget body = state.status == DoorStatus.error
        ? CatchLocalizedErrorState(
            state.error!,
            context: AppErrorContext.event,
            onRetry: () => ref
                .read(hostDoorReadActionsProvider)
                .retryDoorReads(widget.eventId, manage: access.manage),
          )
        : DoorBody(
            state: state,
            format: format,
            onFilter: _session.setFilter,
            onSearch: _session.setQuery,
            onLabel: _session.setLabel,
            onGuestAction: (guest) =>
                unawaited(_guard(() => _session.act(guest), guest.attendeeId)),
            onScan: _openScanner,
            onOpenGuest: access.checkIn
                ? (guest) => unawaited(_openGuest(guest, event))
                : null,
            onHideDone: _session.letGo,
            failure: _failure,
            onRetrySync: () => unawaited(_guard(_session.flushOutbox)),
            onDiscardRefused: () => unawaited(_guard(_session.discardRefused)),
            onRetryReads: () => ref
                .read(hostDoorReadActionsProvider)
                .retryDoorReads(widget.eventId, manage: access.manage),
            claims: claims,
            access: access,
          );
    final scan = access.checkIn
        ? CatchDockAction(
            label: l10n.doorScanTicket,
            icon: CatchIcons.scanQr,
            onPressed: _openScanner,
          )
        : null;
    final walkIn = access.manage
        ? CatchDockAction(
            label: l10n.doorAddWalkIn,
            onPressed: () => unawaited(_addWalkIn()),
          )
        : null;
    const key = ValueKey<String>('door-screen');
    final topBar = CatchTopBar(
      variant: CatchTopBarVariant.live,
      title: event?.title ?? l10n.doorTitle,
      kicker: event == null
          ? null
          : l10n.doorKicker(time: EventFormatters.time(event.startTime)),
      back: CatchTopBarBack(
        label: l10n.doorBack,
        onPressed: () => hostWorkspaceBack(
          context,
          fallback: access.role == null
              ? Routes.hostTodayScreen.path
              : Routes.hostWorkScreen.path,
        ),
      ),
      live: l10n.doorLiveTag,
    );
    final dock = switch ((scan, walkIn)) {
      (final scan?, _) => CatchDock(
        placement: CatchDockPlacement.bar,
        primary: scan,
        secondary: walkIn,
      ),
      (null, final walkIn?) => CatchDock(
        placement: CatchDockPlacement.bar,
        primary: walkIn,
      ),
      (null, null) => null,
    };
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: format,
      // When the door shows panes, they scroll on their own. Asked inside the
      // root, which is what knows how wide the page is.
      child: Builder(
        builder: (context) => DoorBody.panesFor(context, state.status)
            ? CatchScreen.fixed(
                key: key,
                topBar: topBar,
                body: body,
                dock: dock,
              )
            : CatchScreen(key: key, topBar: topBar, body: body, dock: dock),
      ),
    );
  }

  void _openScanner() => setState(() => _scanning = true);

  /// Opens a guest who is coming, to record a payment, or one who is in, to
  /// undo that or record a payment.
  Future<void> _openGuest(HostDoorGuest guest, Event? event) async {
    if (guest.status != HostDoorGuestStatus.checkedIn) {
      if (event != null) await _recordPayment(guest, event);
      return;
    }
    final choice = await showDoorGuestSheet(
      context,
      eventId: widget.eventId,
      manage: widget.access.manage,
      guest: guest,
      mayPay: event != null,
    );
    if (!mounted) return;
    switch (choice) {
      case DoorGuestChoice.undo:
        await _guard(() => _session.undo(guest.attendeeId), guest.attendeeId);
      case DoorGuestChoice.pay when event != null:
        await _recordPayment(guest, event);
      case DoorGuestChoice.pay || null:
        break;
    }
  }

  DoorPayeeProvider _payee(Event event) => doorPayeeProvider(
    organizerId: event.organizerId,
    currency: event.currency,
    eventName: event.name,
  );

  Future<void> _recordPayment(HostDoorGuest guest, Event event) async {
    final payments = ref.read(doorPaymentControllerProvider);
    final operationId = doorOperationId(guest.attendeeId);
    await showDoorPaymentSheet(
      context,
      guestName: guest.name,
      currency: event.currency,
      paidMinor: guest.paidMinor,
      paidCurrency: guest.paidCurrency,
      suggestedMinor: event.priceInPaise * guest.partySize,
      payee: widget.access.manage ? ref.read(_payee(event)) : null,
      onRecord: (entry) => payments.recordForEvent(
        eventId: widget.eventId,
        attendeeId: guest.attendeeId,
        entry: entry,
        clientOperationId: operationId,
      ),
    );
  }

  Future<void> _addWalkIn() async {
    final row = await showCatchBottomSheet<EventAttendeeImportRow>(
      context: context,
      builder: (context) => const HostManualAttendeeSheet(),
    );
    if (row == null || !mounted) return;
    await _guard(() async {
      final result = await _session.addWalkIn(row);
      if (!mounted) return;
      final event =
          ref.read(watchEventProvider(widget.eventId)).value ??
          widget.initialEvent;
      final mayPay =
          result.errors.isEmpty &&
          widget.access.checkIn &&
          event != null &&
          !event.isFree;
      showCatchNotice(
        context,
        result.errors.isEmpty
            ? context.l10n.doorWalkInAdded(name: row.displayName)
            : context.l10n.doorWalkInFailed(name: row.displayName),
        actionLabel: mayPay ? context.l10n.doorPaymentSave : null,
        onAction: mayPay ? () => _payWalkIn(row.displayName, event) : null,
        tone: result.errors.isEmpty
            ? CatchNoticeTone.success
            : CatchNoticeTone.warning,
      );
    });
  }

  /// Records a payment from the walk-in just added. When the name alone does
  /// not say which guest that is, it searches for the name instead.
  void _payWalkIn(String name, Event event) {
    if (!mounted) return;
    final unpaid = ref
        .read(
          doorControllerProvider(widget.eventId, manage: widget.access.manage),
        )
        .guests
        .where(
          (guest) =>
              guest.name == name &&
              (guest.paidMinor ?? 0) == 0 &&
              guest.status == HostDoorGuestStatus.arriving,
        )
        .toList();
    if (unpaid.length == 1) {
      unawaited(_recordPayment(unpaid.single, event));
    } else {
      _session.setQuery(name);
    }
  }

  /// Undoes the last scanned ticket. The scanner has no list to say a failure
  /// in, so it then closes.
  Future<void> _undoScanned(String? attendeeId) async {
    await _guard(_session.undoScanned, attendeeId);
    if (mounted && _failure != null) setState(() => _scanning = false);
  }

  /// Runs a door command and keeps its failure on the page, over
  /// [attendeeId]'s row when it is about one guest.
  Future<void> _guard(
    Future<void> Function() command, [
    String? attendeeId,
  ]) async {
    if (_failure != null) setState(() => _failure = null);
    try {
      // provider-graph: ownership-widget-async-callback:_DoorScreenState._guard:await:command watch CAT156 -- Every command is one of DoorSession's own, which owns the write and its flight. The screen keeps only what last failed, to show it over the guest it was for, and that ends with the screen.
      await command();
    } on Object catch (error) {
      _fail(error, attendeeId);
    }
  }

  /// Runs what nobody asked for, such as sending again once back online. It
  /// leaves a failure the host may not have read yet.
  Future<void> _inBackground(Future<void> Function() command) async {
    try {
      await command();
    } on Object catch (error) {
      if (_failure == null) _fail(error, null);
    }
  }

  void _fail(Object error, String? attendeeId) {
    if (!mounted) return;
    setState(() => _failure = (error: error, attendeeId: attendeeId));
  }
}
