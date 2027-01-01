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
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Car trips (RbProgTrips): every trip with its vendor, plate, route and
/// state.
///
/// Export for the vendors shares the ledger CSV through the kept trip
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
          exporting: _exporting,
          onFilter: (filter) => setState(() => _filter = filter),
          onExport: () => unawaited(_export(program?.title)),
          onOpenTrip: (trip) => unawaited(_openTrip(trip)),
          onRetry: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramTripsReads(widget.programId)),
        ),
      ),
    );
  }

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
      );
      return;
    }
    final actions = ref.read(programTripActionsProvider.notifier);
    final logger = ref.read(errorLoggerProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final reason = decision.voidReason;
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
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.event,
        );
      }
      return;
    }
    refreshHostProgramTripsIn(container, widget.programId);
  }

  Future<void> _export(String? title) async {
    final l10n = context.l10n;
    final logger = ref.read(errorLoggerProvider);
    setState(() => _exporting = true);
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
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.event,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}
