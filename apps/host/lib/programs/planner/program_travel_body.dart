import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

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
/// chart, arrivals and departures by day, pickup points, hotels, car companies, suggested
/// cars and trips, and Open the live airport desk.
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
    if (state.status != HostProgramStatus.ready) {
      return HostProgramStateBody(status: state.status, onRetry: onRetry);
    }
    final detail = state.program.detail!;
    final busiest = state.busiest;
    final needsYou = state.needsYou;
    final groups = state.plan?.groups ?? const <TransportGroupSuggestion>[];
    final trips = state.trips?.trips;
    return CatchPageBody.screen(
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          minShare: 96,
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
              noteTone: CatchMetricTileTone.warning,
            ),
          ],
        ),
        if (needsYou.isNotEmpty)
          CatchSection(
            title: l10n.hostProgramTravelNeedsYou,
            children: [
              for (final row in needsYou)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-programme-travel-need-${row.legId}',
                  ),
                  marker: CatchIndexRowTone.warning,
                  title: row.partyTitle,
                  subtitle: _needLine(l10n, row),
                  onTap: () => onOpenArrival(row),
                  end: const CatchRowEnd.opens(),
                ),
            ],
          ),
        if (busiest != null)
          CatchSection(
            title: l10n.hostProgramTravelBusiest(
              day: AppTimeFormatters.weekdayDayMonth(busiest.day),
            ),
            note: l10n.hostProgramPeople(count: busiest.people),
            dividers: CatchSectionPlacement.none,
            children: [
              CatchBarIndicator.chart(
                label: l10n.hostProgramTravelChart(
                  day: AppTimeFormatters.weekdayDayMonth(busiest.day),
                ),
                bars: [
                  for (final (hour, people) in state.windows(busiest.day))
                    CatchBarIndicatorBar(
                      label: DateFormat.j().format(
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
            label: l10n.hostProgramAdd,
            onPressed: () => onLink(HostProgramTravelLink.addArrival),
          ),
          empty: l10n.hostProgramTravelByDayEmpty,
          children: [
            for (final day in state.days)
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-programme-travel-day-${day.day.toIso8601String()}',
                ),
                date: CatchIndexRowDate(
                  day: AppTimeFormatters.shortWeekday(day.day),
                  date: '${day.day.day}',
                ),
                title: AppTimeFormatters.weekdayDayMonth(day.day),
                badge: day == busiest
                    ? CatchIndexRowBadge(
                        label: l10n.hostProgramTravelBusiestBadge,
                        tone: CatchBadgeTone.warning,
                      )
                    : null,
                end: CatchRowEnd.value(
                  l10n.hostProgramPeople(count: day.people),
                ),
                onTap: () => onOpenDay(day.day),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelLeavingByDay,
          // A departure leaves from a hotel, and one added before the others
          // are read could be a second one for the same guest.
          action: detail.hotels.isEmpty || state.departures == null
              ? null
              : CatchSectionAction(
                  label: l10n.hostProgramAdd,
                  onPressed: () => onLink(HostProgramTravelLink.addDeparture),
                ),
          empty: state.departures == null
              ? null
              : detail.hotels.isEmpty
              ? l10n.hostProgramTravelLeavingNoHotel
              : l10n.hostProgramTravelLeavingEmpty,
          children: [
            if (state.departuresError case final error?)
              CatchLocalizedErrorBanner(
                error,
                key: const ValueKey<String>('host-programme-departures-error'),
                onRetry: onRetry,
              )
            else if (state.departures == null)
              const CatchLoadingIndicator(),
            for (final (:day, :people) in state.departureDays)
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-programme-travel-leaving-'
                  '${day?.toIso8601String() ?? 'none'}',
                ),
                date: day == null
                    ? null
                    : CatchIndexRowDate(
                        day: AppTimeFormatters.shortWeekday(day),
                        date: '${day.day}',
                      ),
                title: day == null
                    ? l10n.hostProgramTravelNoTimeYet
                    : AppTimeFormatters.weekdayDayMonth(day),
                end: CatchRowEnd.value(l10n.hostProgramPeople(count: people)),
                onTap: () => onOpenDepartureDay(day),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelPickups,
          action: CatchSectionAction(
            label: l10n.hostProgramAdd,
            onPressed: () => onLink(HostProgramTravelLink.addPickup),
          ),
          empty: l10n.hostProgramTravelPickupsEmpty,
          children: [
            for (final point in detail.pickupPoints)
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-programme-pickup-${point.pickupPointId}',
                ),
                icon: CatchIcons.arrivals,
                title: point.label,
                subtitle: point.meetingZone,
                end: const CatchRowEnd.opens(),
                onTap: () => onOpenPickup(point),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelHotels,
          action: CatchSectionAction(
            label: l10n.hostProgramAdd,
            onPressed: () => onLink(HostProgramTravelLink.addHotel),
          ),
          empty: l10n.hostProgramTravelHotelsEmpty,
          children: [
            for (final hotel in detail.hotels)
              CatchIndexRow(
                key: ValueKey<String>('host-programme-hotel-${hotel.hotelId}'),
                icon: CatchIcons.hotel,
                title: hotel.name,
                subtitle: hotel.address,
                end: const CatchRowEnd.opens(),
                onTap: () => onOpenHotel(hotel),
              ),
            if (detail.hotels.isNotEmpty)
              CatchIndexRow(
                key: const ValueKey<String>('host-programme-rooms'),
                title: l10n.hostProgramTravelRooms,
                subtitle: l10n.hostProgramTravelRoomsBody,
                end: const CatchRowEnd.opens(),
                onTap: () => onLink(HostProgramTravelLink.rooms),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelVendors,
          action: CatchSectionAction(
            label: l10n.hostProgramAdd,
            onPressed: () => onLink(HostProgramTravelLink.addVendor),
          ),
          // No car companies is an answer only once they are read.
          empty: state.vendors == null
              ? null
              : l10n.hostProgramTravelVendorsEmpty,
          children: [
            if (state.vendorsError case final error?)
              CatchLocalizedErrorBanner(
                error,
                key: const ValueKey<String>('host-programme-vendors-error'),
                onRetry: onRetry,
              )
            else if (state.vendors == null)
              const CatchLoadingIndicator(),
            for (final vendor in state.vendors ?? const <ProgramVendorOption>[])
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-programme-vendor-${vendor.vendorId}',
                ),
                icon: CatchIcons.taxi,
                title: vendor.name,
                end: const CatchRowEnd.opens(),
                onTap: () => onOpenVendor(vendor),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramTravelCars,
          // No cars is an answer only once the plan is read.
          empty: state.plan == null ? null : l10n.hostProgramTravelCarsEmpty,
          children: [
            if (state.planError case final error?)
              CatchLocalizedErrorBanner(
                error,
                key: const ValueKey<String>('host-programme-cars-error'),
                onRetry: onRetry,
              )
            else if (state.plan == null)
              const CatchLoadingIndicator(),
            for (final group in groups)
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-programme-car-${group.legIds.join('-')}',
                ),
                icon: CatchIcons.taxi,
                title: group.vehicleClassLabel,
                subtitle: l10n.hostProgramTravelCarLine(
                  hotel: group.destinationLabel,
                  time: AppTimeFormatters.time(group.earliestCurbAt),
                ),
                end: CatchRowEnd.value(
                  l10n.hostProgramPeople(count: group.passengers),
                ),
                onTap: null,
              ),
          ],
        ),
        CatchSection(
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('host-programme-trips'),
              icon: CatchIcons.route,
              title: l10n.hostProgramTravelTrips,
              subtitle: trips == null
                  ? null
                  : l10n.hostProgramTravelTripsBody(count: trips.length),
              end: const CatchRowEnd.opens(),
              onTap: () => onLink(HostProgramTravelLink.trips),
            ),
          ],
        ),
        CatchButton(
          key: const ValueKey<String>('host-programme-travel-desk'),
          label: l10n.hostProgramTravelDesk,
          variant: CatchButtonVariant.secondary,
          leading: CatchIcon(CatchIcons.live),
          fullWidth: true,
          onPressed: onOpenDesk,
        ),
      ],
    );
  }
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
