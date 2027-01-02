import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where a Travel row or link leads.
enum HostProgramTravelLink {
  trips,
  rooms,
  addArrival,
  addDeparture,
  addPickup,
  addHotel,
  addVendor,
}

/// Travel in board order: three numbers, Needs you, the busiest day as a
/// chart, arrivals and departures by day and suggested cars. Beside them on a
/// wide window, under them on a phone: car trips, the live airport desk, pickup
/// points, hotels and car companies.
class HostProgramTravelBody extends StatelessWidget {
  const HostProgramTravelBody({
    super.key,
    required this.state,
    required this.onLink,
    required this.onOpenPickup,
    required this.onOpenHotel,
    required this.onOpenArrival,
    required this.onOpenDay,
    required this.onOpenDepartureDay,
    required this.onOpenVendor,
    required this.onOpenDesk,
    required this.onRetry,
  });

  final HostProgramTravelState state;
  final ValueChanged<HostProgramTravelLink> onLink;
  final ValueChanged<ProgramStation> onOpenPickup;
  final ValueChanged<ProgramHotel> onOpenHotel;
  final ValueChanged<ArrivalsRosterRow> onOpenArrival;
  final ValueChanged<DateTime> onOpenDay;

  /// Null opens the departures with no time yet.
  final ValueChanged<DateTime?> onOpenDepartureDay;
  final ValueChanged<ProgramVendorOption> onOpenVendor;

  /// Null when there is no pickup point yet.
  final VoidCallback? onOpenDesk;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Two rows of grey shapes for a list that is still on its way, while the
    // rest of the page is here.
    final loading = [
      for (var row = 0; row < 2; row++)
        const CatchSkeleton.content(
          child: CatchLinkRow(
            title: CatchSkeleton.sampleRecordTitle,
            value: CatchSkeleton.sampleMetadataText,
            onTap: null,
          ),
        ),
    ];
    return CatchDataBody<HostProgramTravelState>(
      data: switch (state.status) {
        HostProgramStatus.loading => const CatchData.loading(),
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramTravelFailed,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramStatus.ready => CatchData.ready(state),
      },
      sample: hostProgramTravelSample,
      sectionsBuilder: (state) {
        final busiest = state.busiest;
        final windows = busiest == null
            ? const <(int, int)>[]
            : state.windows(busiest.day);
        return [
          CatchMetricSection(
            children: [
              CatchMetricTile.stat(
                label: l10n.hostProgramTravelFlying,
                value: '${state.flyingIn}',
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramTravelWithFlight,
                value: '${state.withFlight}',
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramTravelMissing,
                value: '${state.missing ?? '–'}',
              ),
            ],
          ),
          if (state.needsYou.isNotEmpty ||
              _failure(HostProgramTravelPart.needsYou) != null)
            CatchSection(
              title: l10n.hostProgramTravelNeedsYou,
              children: [
                if (_failure(HostProgramTravelPart.needsYou)
                    case final message?)
                  CatchNotice.inline(
                    key: const ValueKey<String>(
                      'host-programme-travel-failure',
                    ),
                    tone: CatchNoticeTone.danger,
                    body: message,
                  ),
                for (final row in state.needsYou)
                  CatchTaskRow(
                    key: ValueKey<String>(
                      'host-programme-travel-need-${row.legId}',
                    ),
                    tone: CatchIndexRowTone.warning,
                    title: row.partyTitle,
                    support: _needLine(l10n, row),
                    onTap: () => onOpenArrival(row),
                  ),
              ],
            ),
          // One time alone has nothing beside it to compare.
          if (busiest != null && windows.length > 1)
            CatchSection(
              title: l10n.hostProgramTravelBusiest(
                day: AppTimeFormatters.weekdayDayMonth(busiest.day),
              ),
              note: l10n.hostProgramPeople(count: busiest.people),
              children: [
                CatchBarIndicator.chart(
                  label: l10n.hostProgramTravelChart(
                    day: AppTimeFormatters.weekdayDayMonth(busiest.day),
                  ),
                  bars: [
                    for (final (hour, people) in windows)
                      CatchBarIndicatorBar(
                        label: AppTimeFormatters.hour(
                          DateTime(
                            busiest.day.year,
                            busiest.day.month,
                            busiest.day.day,
                            hour,
                          ),
                        ),
                        value: people,
                      ),
                  ],
                ),
              ],
            ),
          CatchSection(
            title: l10n.hostProgramTravelByDay,
            action: CatchSectionAction(
              label: l10n.hostProgramJourneyNew,
              onPressed: () => onLink(HostProgramTravelLink.addArrival),
            ),
            empty: l10n.hostProgramTravelByDayEmpty,
            children: [
              if (_failure(HostProgramTravelPart.arrivals) case final message?)
                CatchNotice.inline(
                  key: const ValueKey<String>('host-programme-travel-failure'),
                  tone: CatchNoticeTone.danger,
                  body: message,
                ),
              for (final day in state.days)
                CatchLinkRow(
                  key: ValueKey<String>(
                    'host-programme-travel-day-${day.day.toIso8601String()}',
                  ),
                  title: AppTimeFormatters.weekdayDayMonth(day.day),
                  value: l10n.hostProgramPeople(count: day.people),
                  onTap: () => onOpenDay(day.day),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramTravelLeavingByDay,
            // A departure leaves from a hotel, and one added before the others
            // are read could be a second one for the same guest.
            action: state.hotels.isEmpty || state.departures == null
                ? null
                : CatchSectionAction(
                    label: l10n.hostProgramDepartureNew,
                    onPressed: () => onLink(HostProgramTravelLink.addDeparture),
                  ),
            empty: state.hotels.isEmpty
                ? l10n.hostProgramTravelLeavingNoHotel
                : l10n.hostProgramTravelLeavingEmpty,
            children: [
              if (_failure(HostProgramTravelPart.departures)
                  case final message?)
                CatchNotice.inline(
                  key: const ValueKey<String>('host-programme-travel-failure'),
                  tone: CatchNoticeTone.danger,
                  body: message,
                ),
              if (state.departuresError case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  key: const ValueKey<String>(
                    'host-programme-departures-error',
                  ),
                  title: l10n.hostStaffDeparturesErrorTitle,
                  onRetry: onRetry,
                )
              else if (state.departures == null)
                ...loading,
              for (final (:day, :people) in state.departureDays)
                CatchLinkRow(
                  key: ValueKey<String>(
                    'host-programme-travel-leaving-'
                    '${day?.toIso8601String() ?? 'none'}',
                  ),
                  title: day == null
                      ? l10n.hostProgramTravelNoTimeYet
                      : AppTimeFormatters.weekdayDayMonth(day),
                  value: l10n.hostProgramPeople(count: people),
                  onTap: () => onOpenDepartureDay(day),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramTravelCars,
            empty: l10n.hostProgramTravelCarsEmpty,
            children: [
              if (state.planError case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  key: const ValueKey<String>('host-programme-cars-error'),
                  title: l10n.hostStaffDispatchErrorTitle,
                  onRetry: onRetry,
                )
              else if (state.plan == null)
                ...loading,
              for (final group
                  in state.plan?.groups ?? const <TransportGroupSuggestion>[])
                CatchFactRow(
                  key: ValueKey<String>(
                    'host-programme-car-${group.legIds.join('-')}',
                  ),
                  label: group.vehicleClassLabel,
                  value: [
                    l10n.hostProgramTravelCarLine(
                      hotel: group.destinationLabel,
                      time: AppTimeFormatters.time(group.earliestCurbAt),
                    ),
                    l10n.hostProgramPeople(count: group.passengers),
                  ].join(' · '),
                ),
            ],
          ),
        ];
      },
      asideBuilder: (state) => [
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('host-programme-trips'),
              title: l10n.hostProgramTravelTrips,
              support: switch (state.trips?.trips) {
                final trips? => l10n.hostProgramTravelTripsBody(
                  count: trips.length,
                ),
                null => null,
              },
              onTap: () => onLink(HostProgramTravelLink.trips),
            ),
            if (onOpenDesk case final open?)
              CatchLinkRow(
                key: const ValueKey<String>('host-programme-travel-desk'),
                title: l10n.hostProgramTravelDesk,
                onTap: open,
              ),
            if (state.hotels.isNotEmpty)
              CatchLinkRow(
                key: const ValueKey<String>('host-programme-rooms'),
                title: l10n.hostProgramTravelRooms,
                support: l10n.hostProgramTravelRoomsBody,
                onTap: () => onLink(HostProgramTravelLink.rooms),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelPickups,
          action: CatchSectionAction(
            label: l10n.hostProgramTravelAddPickup,
            onPressed: () => onLink(HostProgramTravelLink.addPickup),
          ),
          empty: l10n.hostProgramTravelPickupsEmpty,
          children: [
            for (final point in state.pickupPoints)
              CatchLinkRow(
                key: ValueKey<String>(
                  'host-programme-pickup-${point.pickupPointId}',
                ),
                title: point.label,
                support: point.meetingZone,
                onTap: () => onOpenPickup(point),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelHotels,
          action: CatchSectionAction(
            label: l10n.hostProgramTravelAddHotel,
            onPressed: () => onLink(HostProgramTravelLink.addHotel),
          ),
          empty: l10n.hostProgramTravelHotelsEmpty,
          children: [
            for (final hotel in state.hotels)
              CatchLinkRow(
                key: ValueKey<String>('host-programme-hotel-${hotel.hotelId}'),
                title: hotel.name,
                support: hotel.address,
                onTap: () => onOpenHotel(hotel),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelVendors,
          action: CatchSectionAction(
            label: l10n.hostProgramTravelAddVendor,
            onPressed: () => onLink(HostProgramTravelLink.addVendor),
          ),
          empty: l10n.hostProgramTravelVendorsEmpty,
          children: [
            if (_failure(HostProgramTravelPart.vendors) case final message?)
              CatchNotice.inline(
                key: const ValueKey<String>('host-programme-travel-failure'),
                tone: CatchNoticeTone.danger,
                body: message,
              ),
            if (state.vendorsError case final error?)
              CatchLocalizedErrorBanner(
                error,
                key: const ValueKey<String>('host-programme-vendors-error'),
                title: l10n.hostProgramVendorsFailed,
                onRetry: onRetry,
              )
            else if (state.vendors == null)
              ...loading,
            for (final vendor in state.vendors ?? const <ProgramVendorOption>[])
              CatchLinkRow(
                key: ValueKey<String>(
                  'host-programme-vendor-${vendor.vendorId}',
                ),
                title: vendor.name,
                onTap: () => onOpenVendor(vendor),
              ),
          ],
        ),
      ],
    );
  }

  /// What a sheet opened from [part] could not save.
  String? _failure(HostProgramTravelPart part) => switch (state.failure) {
    (part: final failed, :final message) when failed == part => message,
    _ => null,
  };
}

String _needLine(AppLocalizations l10n, ArrivalsRosterRow row) {
  final flight = row.flightNumber ?? l10n.hostProgramTravelNoFlight;
  return switch (row.unavailableReason) {
    TimingUnavailableReason.diverted => l10n.hostProgramTravelDiverted(
      flight: flight,
    ),
    TimingUnavailableReason.cancelled => l10n.hostProgramTravelCancelled(
      flight: flight,
    ),
    TimingUnavailableReason.missingTiming ||
    null => l10n.hostProgramTravelNoTime(flight: flight),
  };
}
