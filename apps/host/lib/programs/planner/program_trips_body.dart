import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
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

/// A trip that was cancelled, or is still on the road after its
/// expected arrival.
bool programTripNeedsLook(ProgramTripSummary trip, DateTime now) =>
    trip.status == TransportTripStatus.cancelled ||
    (trip.status == TransportTripStatus.enRoute &&
        (trip.estimatedArriveAt?.isBefore(now) ?? false));

/// The trip ledger in board order: four numbers, the filters, and the trips: a
/// table where there is room for its columns, rows on a phone.
class HostProgramTripsBody extends StatelessWidget {
  const HostProgramTripsBody({
    super.key,
    required this.state,
    required this.now,
    required this.filter,
    required this.onFilter,
    required this.onOpenTrip,
    required this.onRetry,
    this.failure,
  });

  final HostProgramReport<ProgramTripList> state;
  final DateTime now;
  final HostProgramTripFilter filter;
  final ValueChanged<HostProgramTripFilter> onFilter;
  final ValueChanged<ProgramTripSummary> onOpenTrip;
  final VoidCallback onRetry;

  /// Why the last change to a trip, or the link for its driver, failed.
  final ({String tripId, String message})? failure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = state.value;
    return CatchDataBody<ProgramTripList>(
      data: switch (state.status) {
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramStatus.ready when list != null && list.trips.isEmpty =>
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.taxi,
              title: l10n.hostProgramTripsNone,
              message: l10n.hostProgramTripsNoneBody,
            ),
          ),
        HostProgramStatus.ready when list != null => CatchData.ready(list),
        _ => const CatchData.loading(),
      },
      sample: hostProgramTripsSample,
      sectionsBuilder: (list) {
        final trips = list.trips;
        final vendors = <String, int>{};
        for (final trip in trips) {
          final name = trip.vendorName;
          if (name != null) vendors[name] = (vendors[name] ?? 0) + 1;
        }
        final needsLook = trips
            .where((t) => programTripNeedsLook(t, now))
            .length;
        final people = trips
            .where((t) => t.status != TransportTripStatus.voided)
            .fold(0, (sum, t) => sum + t.passengerCount);
        final shown = trips.where((t) => filter.matches(t, now)).toList();
        final failure = this.failure;
        final notice = failure == null
            ? null
            : CatchNotice.inline(
                key: const ValueKey<String>('host-programme-trip-failure'),
                tone: CatchNoticeTone.danger,
                body: failure.message,
              );
        final compact =
            CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
        return [
          CatchMetricSection(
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
                note: needsLook == 0
                    ? null
                    : l10n.hostProgramTripsNeedsLookNote,
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramTripsVendors,
                value: '${vendors.length}',
              ),
            ],
          ),
          CatchStack(
            children: [
              CatchRail(
                label: l10n.hostProgramTravelTrips,
                children: [
                  for (final (value, label, count) in [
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
                      (
                        HostProgramTripFilter.vendor(entry.key),
                        entry.key,
                        entry.value,
                      ),
                  ])
                    CatchChip.selectable(
                      label: label,
                      count: count,
                      selected: filter == value,
                      contractExemption:
                          'A filter of this list; nothing is stored.',
                      onChanged: (_) => onFilter(value),
                    ),
                ],
              ),
              // Five columns leave a phone about five letters each, so there a
              // trip is a row.
              if (compact || shown.isEmpty)
                CatchSection(
                  empty: l10n.hostProgramTripsEmpty,
                  children: [
                    for (final trip in shown) ...[
                      if (trip.tripId == failure?.tripId) ?notice,
                      CatchLinkRow(
                        key: ValueKey<String>(
                          'host-programme-trip-${trip.tripId}',
                        ),
                        title: trip.vendorName ?? l10n.hostProgramTripsNoVendor,
                        support: [
                          AppTimeFormatters.time(trip.departedAt),
                          trip.destinationLabel,
                          l10n.hostProgramGuestCount(
                            count: trip.passengerCount,
                          ),
                          trip.plateDisplay,
                        ].join(' · '),
                        value: programTripBadge(l10n, trip, now).label,
                        onTap: () => onOpenTrip(trip),
                      ),
                    ],
                  ],
                )
              else ...[
                ?notice,
                CatchSurface(
                  child: CatchTable(
                    label: l10n.hostProgramTravelTrips,
                    columns: [
                      CatchTableColumn(
                        label: l10n.hostProgramTripsColumnVendor,
                        variant: CatchTableColumnVariant.title,
                        flex: 2,
                      ),
                      CatchTableColumn(label: l10n.hostProgramTripsColumnLeft),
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
                          key: ValueKey<String>(
                            'host-programme-trip-${trip.tripId}',
                          ),
                          onTap: () => onOpenTrip(trip),
                          cells: [
                            CatchTableCell.title(
                              trip.vendorName ?? l10n.hostProgramTripsNoVendor,
                              subtitle: trip.plateDisplay,
                            ),
                            CatchTableCell.text(
                              AppTimeFormatters.time(trip.departedAt),
                              tone: CatchTableCellTone.secondary,
                            ),
                            CatchTableCell.text(trip.destinationLabel),
                            CatchTableCell.number(trip.passengerCount),
                            CatchTableCell.badge(
                              programTripBadge(l10n, trip, now),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ];
      },
    );
  }
}

/// A trip's state as a badge: On the road, Arrived, Late, Voided or
/// Cancelled.
CatchBadge programTripBadge(
  AppLocalizations l10n,
  ProgramTripSummary trip,
  DateTime now,
) {
  final late =
      trip.status == TransportTripStatus.enRoute &&
      programTripNeedsLook(trip, now);
  return CatchBadge(
    label: switch (trip.status) {
      TransportTripStatus.arrived => l10n.hostProgramTripsArrived,
      TransportTripStatus.voided => l10n.hostProgramTripsVoided,
      TransportTripStatus.cancelled => l10n.hostProgramTripsCancelled,
      TransportTripStatus.enRoute when late => l10n.hostProgramTripsLate,
      TransportTripStatus.enRoute => l10n.hostProgramTripsOnTheRoad,
    },
    tone: late ? CatchBadgeTone.warning : programTripStatusTone(trip.status),
  );
}

/// What a trip's state means. Someone may still wait for a canceled car; a
/// voided trip was put right by hand.
CatchBadgeTone programTripStatusTone(TransportTripStatus status) =>
    switch (status) {
      TransportTripStatus.arrived => CatchBadgeTone.success,
      TransportTripStatus.enRoute => CatchBadgeTone.info,
      TransportTripStatus.cancelled => CatchBadgeTone.danger,
      TransportTripStatus.voided => CatchBadgeTone.neutral,
    };

/// The shape of the ledger while it loads, never shown as text.
final hostProgramTripsSample = ProgramTripList(
  programId: '',
  accessExpiresAt: null,
  trips: [
    for (var trip = 1; trip <= 4; trip++)
      ProgramTripSummary(
        tripId: '$trip',
        pickupPointId: '',
        destinationHotelId: null,
        destinationLabel: CatchSkeleton.sampleLocationText,
        vehicleClassId: '',
        vehicleClassLabel: '',
        manifestSource: TransportManifestSource.dispatchSnapshot,
        plateDisplay: CatchSkeleton.sampleMetadataText,
        vendorId: null,
        vendorName: CatchSkeleton.sampleRecordTitle,
        status: TransportTripStatus.arrived,
        passengerCount: 4,
        departedAt: DateTime(2026),
        arrivedAt: null,
        estimatedArriveAt: null,
        voidReason: null,
        guestNames: const [],
        revision: 0,
      ),
  ],
);
