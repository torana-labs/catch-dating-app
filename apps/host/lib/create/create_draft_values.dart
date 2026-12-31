import 'dart:math' as math;

import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/event_public_details.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/country_markets.dart';

// The create flow's pure draft values: how a saved event refills the draft,
// the details patch the draft becomes, and the date, time, price and plan
// conversions between them.

/// The draft refilled from a saved event's basics, keeping what the saved
/// event does not say. A paid event's cancellation policy comes back; its
/// admission policy, limits and invite code are not in the setup view.
EventDraft createDraftFromSaved(
  EventDraft draft,
  PrivateEventBasicSummary event,
) {
  final details = event.eventDetails;
  final format = details.eventFormat;
  final terms = details.admissionTerms;
  final place = details.meetingLocation;
  final bookingUrl = event.eventSettings.externalBookingUrl;
  final start = createMinutesOf(event.localStartTime);
  final end = details.endTimeMillis;
  return draft.copyWith(
    name: event.name,
    eventLocalDate: event.localDate,
    eventLocalStartTime: event.localStartTime,
    description: details.description ?? draft.description,
    // Without these a resumed event reads as sold on Catch, and saving its
    // tickets would clear the booking page.
    externalBookingMode: bookingUrl != null || draft.externalBookingMode,
    externalEventUrl: bookingUrl ?? draft.externalEventUrl,
    activityKind: format?.activityKind.name ?? draft.activityKind,
    interactionModel: format?.interactionModel.name ?? draft.interactionModel,
    customActivityLabel: format == null
        ? draft.customActivityLabel
        : format.customActivityLabel,
    unitOutcome: format == null
        ? draft.unitOutcome
        : format.eventSuccessPrimitives['unitOutcome'] as String?,
    routePlan: format == null ? draft.routePlan : format.routePlan?.toJson(),
    itinerary: details.itinerary.isEmpty ? draft.itinerary : details.itinerary,
    capacity: terms?.capacityLimit.toString() ?? draft.capacity,
    price: terms == null
        ? draft.price
        : (terms.priceInPaise ~/
                  currencyDefinitionForCode(terms.currency).minorUnitFactor)
              .toString(),
    cancellationPolicy:
        terms == null || terms.cancellationPolicyId == 'notApplicable'
        ? draft.cancellationPolicy
        : terms.cancellationPolicyId,
    accessibility: format?.accessibilityNotes ?? draft.accessibility,
    included: format?.includedNotes ?? draft.included,
    meetingPoint: place?.name ?? draft.meetingPoint,
    meetingLocationAddress: place?.address ?? draft.meetingLocationAddress,
    meetingLocationPlaceId: place?.placeId ?? draft.meetingLocationPlaceId,
    startingPointLat: place?.latitude ?? draft.startingPointLat,
    startingPointLng: place?.longitude ?? draft.startingPointLng,
    locationDetails: place?.notes ?? draft.locationDetails,
    distance: details.distanceKm?.toString() ?? draft.distance,
    paceName: details.pace ?? draft.paceName,
    durationMinutes: end != null && start != null
        ? ((end - event.startTimeMillis) ~/ 60000)
        : draft.durationMinutes,
  );
}

/// The steps of [kept] that hold changes the event does not have yet.
Set<CreateStep> createUnsentSteps(EventDraft kept) => {
  for (final step in CreateStep.values)
    if (kept.unsentSteps.contains(step.name)) step,
};

/// [saved], the draft refilled from the event, with the fields of [kept]'s
/// unsent steps put back over it.
EventDraft createDraftWithUnsent(EventDraft saved, EventDraft kept) {
  final unsent = createUnsentSteps(kept);
  var draft = saved.copyWith(id: kept.id);
  if (unsent.contains(CreateStep.basics)) {
    draft = draft.copyWith(
      name: kept.name,
      description: kept.description,
      activityKind: kept.activityKind,
      customActivityLabel: kept.customActivityLabel,
      interactionModel: kept.interactionModel,
      unitOutcome: kept.unitOutcome,
      routePlan: kept.routePlan,
      routePlanEnabled: kept.routePlanEnabled,
      distance: kept.distance,
      paceName: kept.paceName,
      included: kept.included,
      accessibility: kept.accessibility,
    );
  }
  if (unsent.contains(CreateStep.when)) {
    draft = draft.copyWith(
      eventLocalDate: kept.eventLocalDate,
      eventLocalStartTime: kept.eventLocalStartTime,
      durationMinutes: kept.durationMinutes,
      meetingPoint: kept.meetingPoint,
      meetingLocationAddress: kept.meetingLocationAddress,
      meetingLocationPlaceId: kept.meetingLocationPlaceId,
      startingPointLat: kept.startingPointLat,
      startingPointLng: kept.startingPointLng,
      locationDetails: kept.locationDetails,
    );
  }
  if (unsent.contains(CreateStep.tickets)) {
    draft = draft.copyWith(
      externalBookingMode: kept.externalBookingMode,
      externalEventUrl: kept.externalEventUrl,
      price: kept.price,
      capacity: kept.capacity,
    );
    if (kept.policyEdited ?? false) {
      draft = draft.copyWith(
        admissionPreset: kept.admissionPreset,
        minAge: kept.minAge,
        maxAge: kept.maxAge,
        maxMen: kept.maxMen,
        maxWomen: kept.maxWomen,
        inviteCode: kept.inviteCode,
        dynamicPricingEnabled: kept.dynamicPricingEnabled,
        dynamicPricingStep: kept.dynamicPricingStep,
        dynamicPricingMax: kept.dynamicPricingMax,
        fillPricingEnabled: kept.fillPricingEnabled,
        fillPricingStep: kept.fillPricingStep,
        fillPricingPlaces: kept.fillPricingPlaces,
        fillPricingMax: kept.fillPricingMax,
        cancellationPolicy: kept.cancellationPolicy,
        crossPathsPairInventoryEnabled: kept.crossPathsPairInventoryEnabled,
        crossPathsPairCapacity: kept.crossPathsPairCapacity,
      );
    }
  }
  if (unsent.contains(CreateStep.plan)) {
    draft = draft.copyWith(itinerary: kept.itinerary);
  }
  return draft;
}

/// What the draft's event is saved as; null until a format is chosen. The
/// six formats are a shorter choice than the activities an event can have,
/// so a tennis or custom event keeps its own. [saved] is the event's format
/// on the server: while the activity is the same it is the base, so its live
/// format and settings this flow doesn't show stay. An event of the host's
/// own kind still takes its name, how it runs and what it records from here.
EventFormatSnapshot? createFormatOf(
  EventDraft draft, {
  EventFormatSnapshot? saved,
}) {
  final activity = ActivityKind.values
      .where((kind) => kind.name == draft.activityKind)
      .firstOrNull;
  if (activity == null) return null;
  final base = saved == null || saved.activityKind != activity
      ? _formatFromDraft(draft, activity)
      : activity == ActivityKind.openActivity
      ? _ownKindOver(saved, _formatFromDraft(draft, activity))
      : saved;
  // What is included and how accessible it is ride on the format.
  return base.withPublicDetails(
    accessibility: draft.accessibility,
    included: draft.included,
  );
}

EventFormatSnapshot _formatFromDraft(EventDraft draft, ActivityKind activity) {
  final interaction =
      EventInteractionModel.values
          .where((model) => model.name == draft.interactionModel)
          .firstOrNull ??
      activity.defaultInteractionModel;
  final label = (draft.customActivityLabel ?? '').trim();
  final results = <String, Object?>{'unitOutcome': ?draft.unitOutcome};
  final details = <String, Object?>{'routePlan': ?draft.routePlan};
  if (activity == ActivityKind.openActivity && label.isNotEmpty) {
    return EventFormatSnapshot.custom(
      label: label,
      interactionModel: interaction,
      eventSuccessPrimitives: results,
      activityDetails: details,
    );
  }
  return EventFormatSnapshot(
    activityKind: activity,
    interactionModel: interaction,
    customActivityLabel: label.isEmpty ? null : label,
    // Another way of running it picks its own playbook.
    defaultPlaybookId: interaction == activity.defaultInteractionModel
        ? activity.defaultPlaybookId
        : null,
    eventSuccessPrimitives: results,
    activityDetails: details,
  );
}

/// The [saved] format of the host's own kind with what Create shows taken
/// from [chosen]. Another way of running it drops the settings that belonged
/// to the old one.
EventFormatSnapshot _ownKindOver(
  EventFormatSnapshot saved,
  EventFormatSnapshot chosen,
) {
  final sameStyle = saved.interactionModel == chosen.interactionModel;
  return EventFormatSnapshot(
    version: saved.version,
    activityKind: saved.activityKind,
    interactionModel: chosen.interactionModel,
    customActivityLabel: chosen.customActivityLabel,
    defaultPlaybookId: sameStyle
        ? saved.defaultPlaybookId
        : chosen.defaultPlaybookId,
    defaultModuleIds: sameStyle ? saved.defaultModuleIds : const [],
    eventSuccessPrimitives: {
      if (sameStyle)
        for (final MapEntry(:key, :value)
            in saved.eventSuccessPrimitives.entries)
          if (key != 'unitOutcome') key: value,
      ...chosen.eventSuccessPrimitives,
    },
    activityDetails: saved.activityDetails,
  );
}

/// Selling elsewhere saves the booking page on the event; selling on Catch
/// again clears a saved one, [savedUrl]. The patch is empty when neither has
/// anything to send.
PrivateEventDetailsPatch createBookingPagePatch(
  EventDraft draft, {
  required String? savedUrl,
}) {
  if (!draft.externalBookingMode) {
    return PrivateEventDetailsPatch(
      externalBooking: savedUrl == null ? null : const EventSetupValue.clear(),
    );
  }
  final booking = PrivateEventExternalBooking.forUrl(
    (draft.externalEventUrl ?? '').trim(),
  );
  return PrivateEventDetailsPatch(
    externalBooking: booking.isValid ? EventSetupValue.set(booking) : null,
  );
}

/// The details patch the draft's basics become, the guest details in the
/// format; [includeWhere] adds the duration and meeting place. [saved] is
/// the event's format on the server.
PrivateEventDetailsPatch createBasicsPatch(
  EventDraft draft, {
  EventFormatSnapshot? saved,
  bool includeWhere = false,
}) {
  final format = createFormatOf(draft, saved: saved);
  final description = (draft.description ?? '').trim();
  final distance = double.tryParse(draft.distance ?? '');
  final moves =
      CreateFormat.fromActivityKind(draft.activityKind) == CreateFormat.run;
  final lat = draft.startingPointLat;
  final lng = draft.startingPointLng;
  return PrivateEventDetailsPatch(
    eventFormat: format == null ? null : EventSetupValue.set(format),
    description: description.isEmpty ? null : description,
    distanceKm: moves ? distance : null,
    pace: moves ? draft.paceName : null,
    durationMinutes: includeWhere
        ? EventSetupValue.set(draft.durationMinutes)
        : null,
    meetingLocation:
        includeWhere && draft.meetingPoint != null && lat != null && lng != null
        ? EventMeetingLocation(
            name: draft.meetingPoint!,
            address: draft.meetingLocationAddress,
            placeId: draft.meetingLocationPlaceId,
            latitude: lat,
            longitude: lng,
            notes: (draft.locationDetails ?? '').trim().isEmpty
                ? null
                : draft.locationDetails!.trim(),
          )
        : null,
  );
}

/// The create command's basics for [draft] in the given city; the
/// timezone falls back to the city's own.
PrivateEventBasics createBasicsFor(
  EventDraft draft, {
  required String cityId,
  required String marketId,
  required String? timezone,
}) {
  final city = defaultCityOptions
      .where(
        (option) =>
            option.effectiveCityId == cityId &&
            option.effectiveMarketId == marketId,
      )
      .firstOrNull;
  return PrivateEventBasics(
    name: (draft.name ?? '').trim(),
    city: EventSetupValue.set(
      EventSetupCity(cityId: cityId, marketId: marketId),
    ),
    localDate: draft.eventLocalDate!,
    localStartTime: draft.eventLocalStartTime!,
    timezone: EventSetupValue.set(timezone ?? city?.timeZone ?? ''),
  );
}

/// [patch] without its format, for an event whose format commitments lock.
/// Its distance and pace may still change.
PrivateEventDetailsPatch createPatchWithoutFormat(
  PrivateEventDetailsPatch patch,
) => PrivateEventDetailsPatch(
  description: patch.description,
  distanceKm: patch.distanceKm,
  pace: patch.pace,
  durationMinutes: patch.durationMinutes,
  meetingLocation: patch.meetingLocation,
  itinerary: patch.itinerary,
  admissionTerms: patch.admissionTerms,
  planVisibleToGuests: patch.planVisibleToGuests,
  externalBooking: patch.externalBooking,
);

String createLocalDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String createLocalTime(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// The length that ends [draft]'s event at that time on the clock, or null
/// before it has a start. An event of one day ends at the next such time
/// after its start; one over more days keeps the date it ends on, or a date
/// before it when that would run too long.
int? createDurationTo(
  EventDraft draft,
  int hour,
  int minute, {
  bool multiDay = false,
}) {
  final start = createMinutesOf(draft.eventLocalStartTime);
  if (start == null) return null;
  final clock = hour * 60 + minute;
  return multiDay || draft.durationMinutes >= _day
      ? _durationOver(_daysAfter(draft, start), start, clock)
      : _durationWithinADay(start, clock);
}

/// The length of [draft]'s event when it starts at that time instead. An
/// event over more days still ends when it did; one of a day moves along.
int createDurationFrom(
  EventDraft draft,
  int hour,
  int minute, {
  required bool multiDay,
}) {
  final start = createMinutesOf(draft.eventLocalStartTime);
  if (start == null || !multiDay) return draft.durationMinutes;
  return _durationOver(
    _daysAfter(draft, start),
    hour * 60 + minute,
    (start + draft.durationMinutes) % _day,
  );
}

/// The length of [draft]'s event once it runs over more than one day, or no
/// longer does: it ends at the same time, a day later or on its own night.
int? createDurationOver(EventDraft draft, {required bool multiDay}) {
  final start = createMinutesOf(draft.eventLocalStartTime);
  if (start == null) return null;
  final clock = (start + draft.durationMinutes) % _day;
  if (multiDay) return _durationOver(_daysAfter(draft, start), start, clock);
  final duration = _durationWithinADay(start, clock);
  return duration < _day ? duration : BusinessRules.eventDefaultDurationMinutes;
}

/// The dates [draft]'s event can end on when it runs over more than one day,
/// and the one it ends on now, or null before it has a date and a start. The
/// first is the day after it starts; the last is as far as an event can run
/// and still end at the time it ends now.
({DateTime first, DateTime last, DateTime now})? createEndDates(
  EventDraft draft,
) {
  final date = DateTime.tryParse(draft.eventLocalDate ?? '');
  final start = createMinutesOf(draft.eventLocalStartTime);
  if (date == null || start == null) return null;
  final clock = (start + draft.durationMinutes) % _day;
  DateTime after(int days) => DateTime(date.year, date.month, date.day + days);
  return (
    first: after(1),
    last: after(
      (BusinessRules.eventMaxDurationMinutes + start - clock) ~/ _day,
    ),
    now: after(_daysAfter(draft, start)),
  );
}

/// The length that ends [draft]'s event on [endDate] at the time it ends now,
/// or null for a date it cannot end on.
int? createDurationToDate(EventDraft draft, DateTime endDate) {
  final ends = createEndDates(draft);
  final day = DateTime(endDate.year, endDate.month, endDate.day);
  if (ends == null || day.isBefore(ends.first) || day.isAfter(ends.last)) {
    return null;
  }
  // Whole days on the calendar, whatever the clocks do in between.
  final days = DateTime.utc(day.year, day.month, day.day)
      .difference(DateTime.utc(ends.now.year, ends.now.month, ends.now.day))
      .inDays;
  return draft.durationMinutes + days * _day;
}

const _day = Duration.minutesPerDay;

/// How many dates after its own [draft]'s event ends, starting at [start].
int _daysAfter(EventDraft draft, int start) =>
    (start + draft.durationMinutes) ~/ _day;

int _durationWithinADay(int start, int clock) {
  final duration = (clock - start) % _day;
  if (duration == 0) return _day;
  return math.max(duration, BusinessRules.eventMinDurationMinutes);
}

/// From [start] to [clock], [days] dates on: at least one, and no more than
/// an event can run.
int _durationOver(int days, int start, int clock) {
  const longest = BusinessRules.eventMaxDurationMinutes;
  final last = (longest + start - clock) ~/ _day;
  return math.max(
    days.clamp(1, last) * _day + clock - start,
    BusinessRules.eventMinDurationMinutes,
  );
}

int? createMinutesOf(String? localTime) {
  final parts = localTime?.split(':');
  if (parts == null || parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return hour * 60 + minute;
}

/// The whole units of [currencyCode] the host entered, in its minor units
/// by the currency's own exponent; null when not a price.
int? createPriceMinor(String? whole, {required String currencyCode}) {
  final value = int.tryParse((whole ?? '').trim());
  if (value == null || value < 0) return null;
  return value * currencyDefinitionForCode(currencyCode).minorUnitFactor;
}

/// Plan steps start where the one before ends.
List<EventItineraryItem> createSequenced(List<EventItineraryItem> steps) {
  var offset = 0;
  return [
    for (final step in steps)
      () {
        final placed = step.copyWith(offsetMinutes: offset);
        offset += step.durationMinutes ?? 0;
        return placed;
      }(),
  ];
}

/// Another format starts plain; the one already chosen keeps its own
/// activity, name and route.
EventDraft createDraftWithFormat(EventDraft draft, CreateFormat format) =>
    draft.copyWith(
      activityKind: format.activityKind.name,
      interactionModel: format.activityKind.defaultInteractionModel.name,
      customActivityLabel: null,
      unitOutcome: null,
      routePlan: null,
    );

/// How an event of the host's own kind runs. What it records follows the
/// new way until the host picks again.
EventDraft createDraftWithRunStyle(
  EventDraft draft,
  EventInteractionModel style,
) => draft.copyWith(interactionModel: style.name, unitOutcome: null);
