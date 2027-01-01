import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_controller.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_trips_body.dart';
import 'package:catch_host_app/programs/planner/program_web_link.dart';
import 'package:catch_host_app/programs/planner/widgets/program_trip_sheet.dart';
import 'package:catch_host_app/programs/program_trip_actions_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Car trips (RbProgTrips): every trip with its vendor, plate, route and
/// state.
///
/// Export for the car companies, in the menu, shares the ledger CSV through the kept trip
/// action controller; a trip opens a sheet that runs
/// `markProgramTripArrived` or `voidProgramTrip`, each fenced by the trip
/// revision with its own operation id.
class HostProgramTripsScreen extends ConsumerStatefulWidget {
  const HostProgramTripsScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramTripsScreen> createState() =>
      _HostProgramTripsScreenState();
}

class _HostProgramTripsScreenState
    extends ConsumerState<HostProgramTripsScreen> {
  HostProgramTripFilter _filter = const HostProgramTripFilter.all();
  bool _exporting = false;
  String? _exportFailure;
  ({String tripId, String message})? _failure;

  void _tripFailed(String tripId, String? message) {
    if (!mounted) return;
    setState(
      () => _failure = message == null
          ? null
          : (tripId: tripId, message: message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(
      hostProgramTripsControllerProvider(widget.programId),
    );
    final program = state.program.program;
    final vendor = _filter.vendor;
    final vendorId = vendor == null
        ? null
        : state.value?.trips
              .where((trip) => trip.vendorName == vendor)
              .map((trip) => trip.vendorId)
              .nonNulls
              .firstOrNull;
    return CatchRoot(
      format: programFormat(program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-trips-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program?.title,
          title: l10n.hostProgramTravelTrips,
          actions: [
            if (state.value?.trips.isNotEmpty ?? false)
              CatchActionMenu<VoidCallback>(
                key: const ValueKey<String>('host-programme-trips-more'),
                tooltip: l10n.hostPeopleMoreActions,
                onSelected: (run) => run(),
                items: [
                  CatchActionMenuItem(
                    value: () => unawaited(_export(program?.title)),
                    label: l10n.hostProgramTripsExport,
                    icon: CatchIcons.download,
                    enabled: !_exporting,
                  ),
                ],
              ),
          ],
          button: vendor != null && vendorId != null
              ? CatchTopBarAction(
                  key: const ValueKey<String>('host-programme-trips-bill'),
                  label: l10n.hostProgramBillOpen(vendor: vendor),
                  onPressed: () => openHostProgramPage(
                    context,
                    widget.programId,
                    HostProgramPage.reconcile,
                    id: vendorId,
                  ),
                )
              : null,
        ),
        body: HostProgramTripsBody(
          state: state,
          now: ref.watch(appClockProvider).now(),
          filter: _filter,
          failure: _failure,
          onFilter: (filter) => setState(() => _filter = filter),
          onOpenTrip: (trip) => unawaited(_openTrip(trip)),
          onRetry: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramTripsReads(widget.programId)),
        ),
        dock: switch (_exportFailure) {
          final message? => CatchDock.custom(
            child: CatchNotice.inline(
              key: const ValueKey<String>('host-programme-trips-export-failed'),
              tone: CatchNoticeTone.danger,
              body: message,
            ),
          ),
          null when _exporting => CatchDock.custom(
            child: CatchNotice.inline(body: l10n.hostAudiencePreparingExport),
          ),
          null => null,
        },
      ),
    );
  }

  String _words(Object error) => appErrorMessage(
    error,
    l10n: context.l10n,
    context: AppErrorContext.event,
  );

  String _operationId() =>
      'trip_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 32)}';

  Future<void> _openTrip(ProgramTripSummary trip) async {
    final decision = await showCatchBottomSheet<HostProgramTripDecision>(
      context: context,
      builder: (_) => HostProgramTripSheet(trip: trip),
    );
    if (decision == null || !mounted) return;
    if (decision.share) {
      await shareHostProgramWebLink(
        context,
        programId: widget.programId,
        kind: ProgramWebLinkKind.driverTrip,
        subjectId: trip.tripId,
        subject: context.l10n.hostProgramTripsShareSubject(
          destination: trip.destinationLabel,
        ),
        failed: context.l10n.hostProgramLinkFailed,
        onFailed: (message) => _tripFailed(trip.tripId, message),
      );
      return;
    }
    final actions = ref.read(programTripActionsProvider.notifier);
    final logger = ref.read(errorLoggerProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final reason = decision.voidReason;
    _tripFailed(trip.tripId, null);
    try {
      if (reason == null) {
        await actions.markArrived(
          programId: widget.programId,
          tripId: trip.tripId,
          expectedRevision: trip.revision,
          clientOperationId: _operationId(),
        );
      } else {
        await actions.voidTrip(
          programId: widget.programId,
          tripId: trip.tripId,
          expectedRevision: trip.revision,
          reason: reason,
          clientOperationId: _operationId(),
        );
      }
    } on Object catch (error, stackTrace) {
      logger.logError(error, stackTrace, reason: 'change a programme trip');
      if (mounted) _tripFailed(trip.tripId, _words(error));
      return;
    }
    refreshHostProgramTripsIn(container, widget.programId);
  }

  Future<void> _export(String? title) async {
    final l10n = context.l10n;
    final logger = ref.read(errorLoggerProvider);
    setState(() {
      _exporting = true;
      _exportFailure = null;
    });
    try {
      await ref
          .read(programTripActionsProvider.notifier)
          .exportLedger(
            programId: widget.programId,
            programTitle: title ?? widget.programId,
            subject: l10n.hostProgramTripsExportSubject(program: title ?? ''),
          );
    } on Object catch (error, stackTrace) {
      logger.logError(error, stackTrace, reason: 'export programme trips');
      if (mounted) setState(() => _exportFailure = _words(error));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}
