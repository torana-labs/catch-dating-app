import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/staff/staff_dispatch_body.dart';
import 'package:catch_host_app/programs/staff/staff_dispatch_state.dart';
import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_host_app/programs/staff/staff_operations.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_dispatch_sheet.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_operations_notice_list.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/data/program_projection_lifetime.dart';
import 'package:catch_programmes/data/program_read_snapshots.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_access_policy.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The dispatcher's desk for one pickup point, always night: the cars the
/// plan suggests by curb time and hotel, and the contained sheet that sends
/// one.
///
/// It reads the transport plan and the arrivals roster (offline from the
/// phone's saved copies). Dispatch now checks the dispatcher may still send
/// to that destination, fences each party's revision against the roster
/// and queues the dispatch through the operations outbox, so a dead zone
/// cannot lose a departure.
class StaffDispatchScreen extends ConsumerStatefulWidget {
  const StaffDispatchScreen({
    super.key,
    required this.programId,
    required this.pickupPointId,
    required this.stationLabel,
    this.openCar,
  });

  final String programId;
  final String pickupPointId;
  final String stationLabel;

  /// Opens the sheet for the suggested car at this index once the plan has
  /// loaded; previews and captures.
  final int? openCar;

  @override
  ConsumerState<StaffDispatchScreen> createState() =>
      _StaffDispatchScreenState();
}

class _StaffDispatchScreenState extends ConsumerState<StaffDispatchScreen>
    with StaffOperationsScreen<StaffDispatchScreen> {
  String _plate = '';
  TransportGroupSuggestion? _sending;
  String? _classId;
  String? _vendorId;
  final Set<String> _held = {};
  final _kept = StaffKeptRows<TransportGroupSuggestion>();

  /// The suggested cars sent from here.
  final Set<String> _sent = {};

  /// The cars that are being sent; another one's sheet may be open by then.
  final _saving = <TransportGroupSuggestion>{};

  /// Why a car whose sheet was closed meanwhile could not be sent.
  Object? _leftError;
  Object? _error;
  bool _openCarUsed = false;

  @override
  String get operationsProgramId => widget.programId;

  @override
  String? get operationsPickupPointId => widget.pickupPointId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final operations = watchOperations();
    final plan = catchAsyncStateFromAsyncValue(
      ref.watch(
        programTransportPlanViewProvider(
          widget.programId,
          widget.pickupPointId,
        ),
      ),
    );
    final arrivals = catchAsyncStateFromAsyncValue(
      ref.watch(
        programArrivalsRosterViewProvider(
          widget.programId,
          widget.pickupPointId,
        ),
      ),
    );
    final roster = arrivals.value?.value;
    final access = catchAsyncStateFromAsyncValue(
      ref.watch(programWorkEntryProvider(widget.programId, null)),
    ).value?.value;
    final vehicleClasses = [
      ...(access?.vehicleClasses ?? const <ProgramVehicleClass>[]),
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _sent.removeWhere(
      (car) => staffRefusedLegs(operations.outbox).any(car.split('-').contains),
    );
    final state = switch (plan) {
      // A car without its parties would grow as they come.
      _ when roster == null && arrivals.isLoading =>
        const StaffDispatchState.loading(),
      CatchAsyncState(hasData: true, :final value?) =>
        StaffDispatchState.fromPlan(
          value.value,
          outbox: operations.outbox,
          vehicleClasses: vehicleClasses,
          roster: roster,
          kept: _kept,
          sent: _sent,
          savedAt: value.snapshotAt,
        ),
      CatchAsyncState(hasError: true) => const StaffDispatchState.error(),
      _ => const StaffDispatchState.loading(),
    };
    final notices = operationsNotices(
      operations,
      savedAt: state.savedAt,
      errorInSheet: _sending != null && _error != null,
    );
    final suggested =
        plan.value?.value.groups ?? const <TransportGroupSuggestion>[];
    final openCar = widget.openCar;
    final sending =
        _sending ??
        (!_openCarUsed && openCar != null && openCar < suggested.length
            ? suggested[openCar]
            : null);
    StaffDispatchSheet? sheet;
    if (sending != null && access != null) {
      final vendors = catchAsyncStateFromAsyncValue(
        ref.watch(programVendorsStreamProvider(widget.programId)),
      );
      final active = [
        for (final vendor in vendors.value ?? const <ProgramVendorOption>[])
          if (vendor.active && vendor.boundToProgram) vendor,
      ];
      final holds = sending.readiness == TransportGroupReadiness.ready
          ? [
              for (final candidate
                  in plan.value?.value.groups ??
                      const <TransportGroupSuggestion>[])
                if (candidate.readiness == TransportGroupReadiness.expected &&
                    _sameDestination(sending, candidate))
                  candidate,
            ]
          : const <TransportGroupSuggestion>[];
      final heldGroups = [
        for (final candidate in holds)
          if (_held.contains(candidate.legIds.join(','))) candidate,
      ];
      final passengers = heldGroups.fold(
        sending.passengers,
        (sum, candidate) => sum + candidate.passengers,
      );
      final vendorName = active
          .where((vendor) => vendor.vendorId == _vendorId)
          .firstOrNull
          ?.name;
      sheet = StaffDispatchSheet(
        vehicle:
            vehicleClasses
                .where((vehicle) => vehicle.id == _classId)
                .firstOrNull
                ?.label ??
            sending.vehicleClassLabel,
        summary: [
          ?vendorName,
          l10n.hostStaffDispatchSummary(
            count: passengers,
            destination: sending.destinationLabel,
          ),
        ].join(' · '),
        plate: _plate,
        onPlateChanged: (plate) => setState(() => _plate = plate),
        classes: [
          for (final vehicle in vehicleClasses)
            StaffDispatchChoice(id: vehicle.id, label: vehicle.label),
        ],
        classId: _classId ?? sending.vehicleClassId,
        onClass: (id) => setState(() => _classId = id),
        vendors: [
          for (final vendor in active)
            StaffDispatchChoice(id: vendor.vendorId, label: vendor.name),
        ],
        vendorId: _vendorId,
        onVendor: (id) => setState(() => _vendorId = id),
        vendorNote: switch (vendors) {
          CatchAsyncState(hasError: true) =>
            l10n.hostStaffDispatchVendorsFailed,
          CatchAsyncState(hasData: true) when active.isEmpty =>
            l10n.hostStaffDispatchNoVendors,
          CatchAsyncState(hasData: true) => null,
          _ => l10n.hostStaffDispatchVendorsLoading,
        },
        holds: [
          for (final candidate in holds)
            StaffDispatchChoice(
              id: candidate.legIds.join(','),
              label: l10n.hostStaffDispatchHoldOption(
                time: AppTimeFormatters.time(
                  candidate.earliestCurbAt.toLocal(),
                ),
                count: candidate.passengers,
              ),
            ),
        ],
        held: _held,
        onHold: (id) => setState(() {
          if (!_held.remove(id)) _held.add(id);
        }),
        canDispatch:
            _plate.trim().isNotEmpty &&
            roster != null &&
            operations.accountId != null,
        busy: _saving.contains(sending),
        error: switch (_error) {
          final error? => appErrorMessage(error, l10n: l10n),
          null => null,
        },
        onDispatch: () => unawaited(
          _dispatch(sending, heldGroups, access, operations.accountId),
        ),
        onClose: () => setState(() {
          _sending = null;
          _openCarUsed = true;
        }),
      );
    }
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('staff-dispatch-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: l10n.hostStaffDispatchTitle,
          kicker: widget.stationLabel,
          back: CatchTopBarBack(
            label: l10n.hostStaffDispatchBack,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostWorkScreen.path,
            ),
          ),
        ),
        body: StaffDispatchBody(
          state: state,
          onUpdate: () => setState(() {
            _kept.clear();
            _sent.clear();
          }),
          onDispatch: (group) => setState(() {
            _openCarUsed = true;
            _sending = group;
            _classId = group.vehicleClassId;
            _vendorId = null;
            _held.clear();
            _plate = '';
            _error = null;
          }),
          onRetry: () => ref.invalidate(
            programTransportPlanProvider(
              widget.programId,
              widget.pickupPointId,
            ),
          ),
        ),
        overlay: sheet,
        dock: notices == null && state.unplaced.isEmpty && _leftError == null
            ? null
            : CatchDock.custom(
                child: CatchStack(
                  children: [
                    if (state.unplaced.isNotEmpty)
                      StaffUnplacedNotice(
                        key: const ValueKey<String>('staff-dispatch-unplaced'),
                        reasons: state.unplaced,
                      ),
                    if (_leftError case final error?)
                      CatchNotice.inline(
                        tone: CatchNoticeTone.danger,
                        body: appErrorMessage(error, l10n: l10n),
                      ),
                    if (notices != null) StaffOperationsNoticeList(notices),
                  ],
                ),
              ),
      ),
    );
  }

  Future<void> _dispatch(
    TransportGroupSuggestion group,
    List<TransportGroupSuggestion> held,
    ProgramWorkAccess access,
    String? accountId,
  ) async {
    if (accountId == null || !_saving.add(group)) return;
    // The sheet may hold another car's answers by the time this one is sent.
    final plate = _plate.trim();
    final classId = _classId ?? group.vehicleClassId;
    final vendorId = _vendorId;
    setState(() {
      _error = null;
      _leftError = null;
    });
    try {
      final generation = ref.read(
        programAuthorityGenerationProvider(accountId, widget.programId),
      );
      final authority = programDispatchAccess(
        access,
        widget.pickupPointId,
        group.destinationHotelId,
        now: ref.read(programProjectionClockProvider)(),
      );
      if (!authority.allowed) {
        throw const PermissionException(
          'This route is outside your dispatch access.',
        );
      }
      // provider-graph: ownership-widget-async:_StaffDispatchScreenState._dispatch:await:programArrivalsRosterViewProvider.future planned CAT156 -- Owns pending/error and roster/access-generation checks around the existing operations outbox seam. Preserve access deadlines, actor generation and durable dispatch recovery.
      final view = await ref.read(
        programArrivalsRosterViewProvider(
          widget.programId,
          widget.pickupPointId,
        ).future,
      );
      if (!mounted) return;
      final clock = ref.read(programProjectionClockProvider)();
      if (ref.read(uidProvider).asData?.value != accountId) {
        throw const SignInRequiredException('dispatch this saved manifest');
      }
      if (ref.read(
                programAuthorityGenerationProvider(accountId, widget.programId),
              ) !=
              generation ||
          !isProgramProjectionActive(authority.expiresAt, clock) ||
          !isProgramProjectionActive(
            programProjectionDeadline(
              view.value.accessExpiresAt,
              view.snapshotExpiresAt,
            ),
            clock,
          )) {
        throw const PermissionException(
          'Program access expired. Refresh this view.',
        );
      }
      final accepted =
          await operationsController(accountId)?.dispatch(
            roster: view.value,
            pickupPointId: widget.pickupPointId,
            vehicleClassId: classId,
            plateDisplay: plate,
            legIds: [
              ...group.legIds,
              for (final candidate in held) ...candidate.legIds,
            ],
            destinationHotelId: group.destinationHotelId,
            destinationLabel: group.destinationLabel,
            vendorId: vendorId,
          ) ??
          false;
      if (!mounted) return;
      if (accepted) {
        setState(() {
          if (identical(_sending, group)) _sending = null;
          _openCarUsed = true;
          _sent.addAll([
            for (final left in [group, ...held]) left.legIds.join('-'),
          ]);
        });
      } else {
        final current = ref
            .read(programOperationsStateProvider(widget.programId))
            .asData
            ?.value;
        if (identical(_sending, group)) {
          setState(() => _error = current?.error);
        }
      }
    } on Object catch (error) {
      if (mounted) {
        setState(
          () =>
              identical(_sending, group) ? _error = error : _leftError = error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(group));
    }
  }

  bool _sameDestination(
    TransportGroupSuggestion a,
    TransportGroupSuggestion b,
  ) {
    if (a.destinationHotelId != null || b.destinationHotelId != null) {
      return a.destinationHotelId != null &&
          a.destinationHotelId == b.destinationHotelId;
    }
    return a.destinationLabel == b.destinationLabel;
  }
}
