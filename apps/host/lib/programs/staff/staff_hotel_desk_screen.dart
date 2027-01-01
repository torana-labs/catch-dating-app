import 'dart:async';

import 'package:catch_host_app/programs/program_stay_actions_controller.dart';
import 'package:catch_host_app/programs/program_trip_actions_controller.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_desk_body.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_desk_state.dart';
import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_host_app/programs/staff/staff_saving_rows.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The hotel welcome desk for one hotel, always night: the cars on their
/// way with each guest's room, guests at the desk waiting for keys, and the
/// parties still at the airport. Deliberately narrow: no contact fields and
/// no other hotels.
///
/// It reads the hotel's inbound board live (long lists open 25 rows at a
/// time) and its room board. Departures, in the top bar, and Room list, at
/// the foot of the desk, open the hotel's read-only departures and its
/// allocated rooms (`view=departures`, `view=rooms`).
/// Arrived records a car reaching the hotel (`markProgramTripArrived`);
/// Give keys checks the guest in (`upsertProgramStay`).
class StaffHotelDeskScreen extends ConsumerStatefulWidget {
  const StaffHotelDeskScreen({
    super.key,
    required this.programId,
    required this.hotelId,
    this.now,
  });

  final String programId;
  final String hotelId;

  /// Replaces the wall clock in tests and captures.
  final DateTime Function()? now;

  @override
  ConsumerState<StaffHotelDeskScreen> createState() =>
      _StaffHotelDeskScreenState();
}

class _StaffHotelDeskScreenState extends ConsumerState<StaffHotelDeskScreen> {
  /// The desk shows this many rows of a long list, and this many more each
  /// time More is pressed.
  static const _step = 25;
  int _carsShown = _step;
  int _expectedShown = _step;
  final _saving = StaffSavingRows();

  /// What went wrong, by the car or the guest, until that one is tried again.
  final _errors = <String, Object>{};

  /// The cars marked Arrived from here.
  final _arrivedHere = <String>{};
  final _keptCars = StaffKeptRows<ProgramTripSummary>();
  final _keptGuests = StaffKeptRows<ProgramStay>();

  ProgramHotelInboundStreamProvider get _inbound =>
      programHotelInboundStreamProvider(widget.programId, widget.hotelId);

  @override
  void didUpdateWidget(StaffHotelDeskScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.programId != widget.programId ||
        oldWidget.hotelId != widget.hotelId) {
      _carsShown = _step;
      _expectedShown = _step;
      _keptCars.clear();
      _keptGuests.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = widget.now?.call() ?? DateTime.now();
    final inbound = catchAsyncStateFromAsyncValue(ref.watch(_inbound));
    final rooms = catchAsyncStateFromAsyncValue(
      ref.watch(programHotelRoomsProvider(widget.programId, widget.hotelId)),
    ).value;
    final state = switch (inbound) {
      CatchAsyncState(hasData: true, :final value?) =>
        StaffHotelDeskState.fromInbound(
          value,
          rooms: rooms,
          carsShown: _carsShown,
          expectedShown: _expectedShown,
          keptCars: _keptCars,
          keptGuests: _keptGuests,
        ),
      CatchAsyncState(hasError: true) => const StaffHotelDeskState.error(),
      _ => const StaffHotelDeskState.loading(),
    };
    final revisions = {
      for (final trip in state.cars)
        if (state.carsOnTheWay.contains(trip.tripId))
          trip.tripId: trip.revision,
      for (final stay in state.atDesk)
        if (state.guestsWaiting.contains(stay.stayId))
          stay.stayId: stay.revision,
    };
    _saving.settle((id) => revisions[id]);
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('staff-hotel-desk-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: state.hotelName ?? l10n.hostStaffDutyHotel,
          kicker: switch (state.generatedAt) {
            final at? => l10n.hostStaffHotelKicker(
              time: AppTimeFormatters.time(at.toLocal()),
            ),
            null => l10n.hostStaffHotelKickerPlain,
          },
          back: CatchTopBarBack(
            label: l10n.hostStaffBackToJobs,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostWorkScreen.path,
            ),
          ),
          live: l10n.hostStaffHotelLive,
          button: CatchTopBarAction(
            key: const ValueKey<String>('staff-hotel-departures'),
            label: l10n.hostStaffDeparturesOpen,
            icon: CatchIcons.directions,
            // A phone keeps the whole title and the desk's time.
            compact: CatchTopBarActionMode.icon,
            onPressed: () => context.pushNamed(
              Routes.hostWorkHotelScreen.name,
              pathParameters: {
                'programId': widget.programId,
                'hotelId': widget.hotelId,
              },
              queryParameters: {'view': 'departures'},
            ),
          ),
        ),
        body: StaffHotelDeskBody(
          state: state,
          now: now,
          busy: _saving.ids,
          onArrived: (trip) => unawaited(_arrived(trip)),
          onGiveKeys: (stay) => unawaited(_giveKeys(stay)),
          onRooms: () => context.pushNamed(
            Routes.hostWorkHotelRoomsScreen.name,
            pathParameters: {
              'programId': widget.programId,
              'hotelId': widget.hotelId,
            },
          ),
          onRoomList: () => context.pushNamed(
            Routes.hostWorkHotelScreen.name,
            pathParameters: {
              'programId': widget.programId,
              'hotelId': widget.hotelId,
            },
            queryParameters: {'view': 'rooms'},
          ),
          onMoreCars: () => setState(() => _carsShown += _step),
          onMoreExpected: () => setState(() => _expectedShown += _step),
          arrived: _arrivedHere,
          onUpdateGuests: () => setState(_keptGuests.clear),
          onUpdateCars: () => setState(_keptCars.clear),
          onRetry: () => ref.invalidate(_inbound),
        ),
        // Over the page's foot, where it moves nothing as it comes.
        dock: switch (_errors.values.lastOrNull) {
          final error? => CatchDock.custom(
            child: CatchNotice.inline(
              tone: CatchNoticeTone.danger,
              body: appErrorMessage(error, l10n: l10n),
            ),
          ),
          null => null,
        },
      ),
    );
  }

  Future<void> _arrived(ProgramTripSummary trip) async {
    final arrived = await _run(
      trip.tripId,
      trip.revision,
      () => ref
          .read(programTripActionsProvider.notifier)
          .markArrived(
            programId: widget.programId,
            tripId: trip.tripId,
            expectedRevision: trip.revision,
            clientOperationId:
                'arrive_${trip.tripId.hashCode.abs().toRadixString(36)}_'
                '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
          ),
    );
    if (arrived && mounted) setState(() => _arrivedHere.add(trip.tripId));
  }

  Future<void> _giveKeys(ProgramStay stay) => _run(
    stay.stayId,
    stay.revision,
    () => ref
        .read(programStayActionsProvider.notifier)
        .saveStay(
          programId: widget.programId,
          guestId: stay.guestId,
          hotelId: widget.hotelId,
          stayId: stay.stayId,
          expectedRevision: stay.revision,
          status: ProgramStayStatus.checkedIn,
        ),
  );

  /// Runs one desk command for [id], which is at [revision]. The inbound and
  /// room boards are listeners and deliver the change.
  Future<bool> _run(
    String id,
    int revision,
    Future<Object?> Function() command,
  ) async {
    if (!_saving.start(id, revision)) return false;
    setState(() => _errors.remove(id));
    var saved = false;
    try {
      // provider-graph: ownership-widget-async-callback:_StaffHotelDeskScreenState._run:await:command watch CAT156 -- Each desk command is a program operations controller call passed in by the row; the widget tracks which row is busy and the last error for display only. Lift busy/error into the operations controller in the CAT156 migration.
      await command();
      return saved = true;
    } on Object catch (error) {
      if (mounted) setState(() => _errors[id] = error);
      return false;
    } finally {
      _saving.finish(id, saved: saved);
      if (mounted) setState(() {});
    }
  }
}
