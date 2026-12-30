import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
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
      return HostProgramStateBody(
        status: state.status,
        title: l10n.loadFailedTravel,
        error: state.error ?? state.program.error,
        onRetry: onRetry,
      );
    }
    final detail = state.program.detail!;
    final busiest = state.busiest;
    final needsYou = CatchFilled.of(state.needsYou);
    final days = state.days;
    final departures = state.departures;
    final vendors = state.vendors;
    final plan = state.plan;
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
        // How many are missing takes the guest list too.
        if (!state.guestsRead && state.program.error != null)
          CatchSection.failed(
            key: const ValueKey<String>('host-programme-guests-failed'),
            message: l10n.loadFailedTheGuestList,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          ),
        if (needsYou != null)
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
          action: days.isEmpty
              ? null
              : CatchSectionAction(
                  label: l10n.hostProgramAdd,
                  onPressed: () => onLink(HostProgramTravelLink.addArrival),
                ),
          whenEmpty: CatchEmptyReason.firstUse(
            title: l10n.emptyTravelArrivalsByDayTitle,
            action: CatchEmptyAction(
              key: const ValueKey<String>('host-programme-travel-add-arrival'),
              label: l10n.emptyTravelArrivalsByDayAction,
              onPressed: () => onLink(HostProgramTravelLink.addArrival),
            ),
          ),
          children: [
            for (final day in days)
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
        // A departure leaves from a hotel, and one added before the others
        // are read could be a second one for the same guest.
        if (departures == null)
          if (state.departuresError == null)
            CatchSection.loading(title: l10n.hostProgramTravelLeavingByDay)
          else
            CatchSection.failed(
              key: const ValueKey<String>('host-programme-departures-error'),
              title: l10n.hostProgramTravelLeavingByDay,
              message: l10n.loadFailedDepartures,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            )
        else
          CatchSection(
            title: l10n.hostProgramTravelLeavingByDay,
            action: departures.isEmpty
                ? null
                : CatchSectionAction(
                    label: l10n.hostProgramAdd,
                    onPressed: () => onLink(HostProgramTravelLink.addDeparture),
                  ),
            whenEmpty: detail.hotels.isEmpty
                ? CatchEmptyReason.needsFirst(
                    title: l10n.emptyTravelDeparturesNoHotelYetTitle,
                    action: CatchEmptyAction(
                      key: const ValueKey<String>(
                        'host-programme-travel-hotel-first',
                      ),
                      label: l10n.emptyTravelDeparturesNoHotelYetAction,
                      onPressed: () => onLink(HostProgramTravelLink.addHotel),
                    ),
                  )
                : CatchEmptyReason.firstUse(
                    title: l10n.emptyTravelDeparturesByDayTitle,
                    action: CatchEmptyAction(
                      key: const ValueKey<String>(
                        'host-programme-travel-add-departure',
                      ),
                      label: l10n.emptyTravelArrivalsByDayAction,
                      onPressed: () =>
                          onLink(HostProgramTravelLink.addDeparture),
                    ),
                  ),
            children: [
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
          action: detail.pickupPoints.isEmpty
              ? null
              : CatchSectionAction(
                  label: l10n.hostProgramAdd,
                  onPressed: () => onLink(HostProgramTravelLink.addPickup),
                ),
          whenEmpty: CatchEmptyReason.firstUse(
            title: l10n.emptyTravelPickupPointsTitle,
            action: CatchEmptyAction(
              key: const ValueKey<String>('host-programme-travel-add-pickup'),
              label: l10n.emptyTravelPickupPointsAction,
              onPressed: () => onLink(HostProgramTravelLink.addPickup),
            ),
          ),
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
          action: detail.hotels.isEmpty
              ? null
              : CatchSectionAction(
                  label: l10n.hostProgramAdd,
                  onPressed: () => onLink(HostProgramTravelLink.addHotel),
                ),
          whenEmpty: CatchEmptyReason.firstUse(
            title: l10n.emptyTravelHotelsTitle,
            action: CatchEmptyAction(
              key: const ValueKey<String>('host-programme-travel-add-hotel'),
              label: l10n.emptyTravelDeparturesNoHotelYetAction,
              onPressed: () => onLink(HostProgramTravelLink.addHotel),
            ),
          ),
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
        if (vendors == null)
          if (state.vendorsError == null)
            CatchSection.loading(title: l10n.hostProgramTravelVendors)
          else
            CatchSection.failed(
              key: const ValueKey<String>('host-programme-vendors-error'),
              title: l10n.hostProgramTravelVendors,
              message: l10n.loadFailedCarCompanies,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            )
        else
          CatchSection(
            title: l10n.hostProgramTravelVendors,
            action: vendors.isEmpty
                ? null
                : CatchSectionAction(
                    label: l10n.hostProgramAdd,
                    onPressed: () => onLink(HostProgramTravelLink.addVendor),
                  ),
            whenEmpty: CatchEmptyReason.firstUse(
              title: l10n.emptyTravelCarCompaniesTitle,
              action: CatchEmptyAction(
                key: const ValueKey<String>('host-programme-travel-add-vendor'),
                label: l10n.emptyTravelCarCompaniesAction,
                onPressed: () => onLink(HostProgramTravelLink.addVendor),
              ),
            ),
            children: [
              for (final vendor in vendors)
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
        if (plan == null)
          if (state.planError == null)
            CatchSection.loading(title: l10n.hostProgramTravelCars)
          else
            CatchSection.failed(
              key: const ValueKey<String>('host-programme-cars-error'),
              title: l10n.hostProgramTravelCars,
              message: l10n.loadFailedSuggestedCars,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            )
        else
          CatchSection(
            title: l10n.hostProgramTravelCars,
            // With landing times in, waiting for them is not the reason.
            whenEmpty: CatchEmptyReason.fillsItself(
              title: days.isEmpty
                  ? l10n.emptyTravelSuggestedCarsTitle
                  : l10n.hostProgramTravelCarsEmpty,
            ),
            children: [
              for (final group in plan.groups)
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
