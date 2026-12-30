import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The ledger filters: everything, the trips that need a look, or one
/// vendor's (by vendor name).
@immutable
class HostProgramTripFilter {
  const HostProgramTripFilter.all() : vendor = null, needsLook = false;
  const HostProgramTripFilter.needsLook() : vendor = null, needsLook = true;
  const HostProgramTripFilter.vendor(String this.vendor) : needsLook = false;

  final String? vendor;
  final bool needsLook;

  bool matches(ProgramTripSummary trip, DateTime now) {
    if (needsLook) return programTripNeedsLook(trip, now);
    if (vendor != null) return trip.vendorName == vendor;
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is HostProgramTripFilter &&
      other.vendor == vendor &&
      other.needsLook == needsLook;

  @override
  int get hashCode => Object.hash(vendor, needsLook);
}

/// A trip that was voided or cancelled, or is still on the road after its
/// expected arrival.
bool programTripNeedsLook(ProgramTripSummary trip, DateTime now) =>
    trip.status == TransportTripStatus.voided ||
    trip.status == TransportTripStatus.cancelled ||
    (trip.status == TransportTripStatus.enRoute &&
        (trip.estimatedArriveAt?.isBefore(now) ?? false));

/// The trip ledger in board order: four numbers, the filters with Export
/// for the vendors, and the trips as a table.
class HostProgramTripsBody extends StatelessWidget {
  const HostProgramTripsBody({
    super.key,
    required this.state,
    required this.now,
    required this.filter,
    required this.onFilter,
    required this.onExport,
    required this.onOpenTrip,
    required this.onRetry,
    this.exporting = false,
  });

  final HostProgramReport<ProgramTripList> state;
  final DateTime now;
  final HostProgramTripFilter filter;
  final ValueChanged<HostProgramTripFilter> onFilter;
  final VoidCallback onExport;
  final ValueChanged<ProgramTripSummary> onOpenTrip;
  final VoidCallback onRetry;
  final bool exporting;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = state.value;
    if (state.status != HostProgramStatus.ready || list == null) {
      return HostProgramStateBody(
        status: state.status,
        title: l10n.loadFailedTrips,
        error: state.error ?? state.program.error,
        onRetry: onRetry,
      );
    }
    final trips = list.trips;
    // Four zeros and a filter over nothing say less than this does.
    if (trips.isEmpty) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.fillsItself(title: l10n.emptyTripsNoneTitle),
          icon: CatchIcons.taxi,
        ),
      );
    }
    final vendors = <String, int>{};
    for (final trip in trips) {
      final name = trip.vendorName;
      if (name != null) vendors[name] = (vendors[name] ?? 0) + 1;
    }
    final needsLook = trips.where((t) => programTripNeedsLook(t, now)).length;
    final people = trips
        .where((t) => t.status != TransportTripStatus.voided)
        .fold(0, (sum, t) => sum + t.passengerCount);
    final shown = CatchFilled.of(
      trips.where((t) => filter.matches(t, now)).toList(),
    );
    final filters = [
      (
        const HostProgramTripFilter.all(),
        l10n.hostProgramGuestsAll,
        trips.length,
      ),
      (
        const HostProgramTripFilter.needsLook(),
        l10n.hostProgramTripsNeedsLook,
        needsLook,
      ),
      for (final entry in vendors.entries)
        (HostProgramTripFilter.vendor(entry.key), entry.key, entry.value),
    ];
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: shown == null
          ? CatchEmptyState.because(
              CatchEmptyReason.noMatch(
                title: l10n.emptyTripsTitle,
                clear: CatchEmptyAction(
                  key: const ValueKey<String>('host-programme-trips-show-all'),
                  label: l10n.emptyEventGuestsLabelWithNoMatchAction,
                  onPressed: () => onFilter(const HostProgramTripFilter.all()),
                ),
              ),
              icon: CatchIcons.search,
            )
          : null,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          minShare: 96,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostProgramTripsTrips,
              value: '${trips.length}',
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramTripsPeople,
              value: '$people',
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramTripsNeedsLook,
              value: '$needsLook',
              note: needsLook == 0 ? null : l10n.hostProgramTripsNeedsLookNote,
              noteTone: CatchMetricTileTone.warning,
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramTripsVendors,
              value: '${vendors.length}',
            ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          justify: CatchStackJustify.between,
          align: CatchStackAlign.center,
          wrap: true,
          children: [
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g6,
              wrap: true,
              children: [
                for (final (value, label, count) in filters)
                  CatchChip.choice(
                    label: label,
                    count: count,
                    selected: filter == value,
                    mode: CatchChipMode.single,
                    size: CatchChipSize.sm,
                    onPressed: () => onFilter(value),
                  ),
              ],
            ),
            CatchButton(
              key: const ValueKey<String>('host-programme-trips-export'),
              label: l10n.hostProgramTripsExport,
              variant: CatchButtonVariant.secondary,
              size: CatchButtonSize.md,
              leading: CatchIcon(CatchIcons.download),
              status: exporting
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: exporting ? null : onExport,
            ),
          ],
        ),
        // Six columns leave a phone about four letters each, so there a trip is
        // a row.
        if (shown == null)
          ...const <Widget>[]
        else if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact)
          CatchSection(
            children: [
              for (final trip in shown)
                CatchIndexRow(
                  key: ValueKey<String>('host-programme-trip-${trip.tripId}'),
                  title: trip.vendorName ?? l10n.hostProgramTripsNoVendor,
                  subtitle: [
                    AppTimeFormatters.time(trip.departedAt),
                    trip.destinationLabel,
                    l10n.hostProgramGuestCount(count: trip.passengerCount),
                  ].join(' · '),
                  meta: trip.plateDisplay,
                  end: CatchRowEnd.valueBadge(
                    programTripRowBadge(l10n, trip, now),
                  ),
                  onTap: () => onOpenTrip(trip),
                ),
            ],
          )
        else
          CatchSurface(
            block: CatchSurfaceBlock.floating,
            child: CatchTable(
              label: l10n.hostProgramTravelTrips,
              columns: [
                CatchTableColumn(label: l10n.hostProgramTripsColumnTrip),
                CatchTableColumn(label: l10n.hostProgramTripsColumnLeft),
                CatchTableColumn(
                  label: l10n.hostProgramTripsColumnVendor,
                  variant: CatchTableColumnVariant.title,
                  flex: 2,
                ),
                CatchTableColumn(
                  label: l10n.hostProgramTripsColumnRoute,
                  flex: 2,
                ),
                CatchTableColumn(
                  label: l10n.hostProgramTripsColumnPeople,
                  variant: CatchTableColumnVariant.number,
                ),
                CatchTableColumn(
                  label: l10n.hostProgramTripsColumnState,
                  variant: CatchTableColumnVariant.badge,
                ),
              ],
              children: [
                for (final trip in shown)
                  CatchTableRow.cells(
                    key: ValueKey<String>('host-programme-trip-${trip.tripId}'),
                    onTap: () => onOpenTrip(trip),
                    cells: [
                      CatchTableCell.text(
                        trip.tripId.length > 8
                            ? trip.tripId.substring(0, 8)
                            : trip.tripId,
                      ),
                      CatchTableCell.text(
                        AppTimeFormatters.time(trip.departedAt),
                        tone: CatchTableCellTone.secondary,
                      ),
                      CatchTableCell.title(
                        trip.vendorName ?? l10n.hostProgramTripsNoVendor,
                        subtitle: trip.plateDisplay,
                      ),
                      CatchTableCell.text(trip.destinationLabel),
                      CatchTableCell.number(trip.passengerCount),
                      CatchTableCell.badge(programTripBadge(l10n, trip, now)),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A trip's state as a badge: On the road, Arrived, Late, Voided or
/// Cancelled.
CatchBadge programTripBadge(
  AppLocalizations l10n,
  ProgramTripSummary trip,
  DateTime now,
) => switch (trip.status) {
  TransportTripStatus.arrived => CatchBadge(
    label: l10n.hostProgramTripsArrived,
    tone: CatchBadgeTone.success,
  ),
  TransportTripStatus.voided => CatchBadge(
    label: l10n.hostProgramTripsVoided,
    tone: CatchBadgeTone.warning,
  ),
  TransportTripStatus.cancelled => CatchBadge(
    label: l10n.hostProgramTripsCancelled,
    tone: CatchBadgeTone.warning,
  ),
  TransportTripStatus.enRoute when programTripNeedsLook(trip, now) =>
    CatchBadge(label: l10n.hostProgramTripsLate, tone: CatchBadgeTone.warning),
  TransportTripStatus.enRoute => CatchBadge(
    label: l10n.hostProgramTripsOnTheRoad,
    tone: CatchBadgeTone.info,
  ),
};

/// [programTripBadge] as a row draws it.
CatchIndexRowBadge programTripRowBadge(
  AppLocalizations l10n,
  ProgramTripSummary trip,
  DateTime now,
) {
  final badge = programTripBadge(l10n, trip, now);
  return CatchIndexRowBadge(label: badge.label, tone: badge.tone);
}
