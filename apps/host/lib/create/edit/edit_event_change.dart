import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';

/// One change in the host's words: what guests see now, and what they will.
typedef EditEventChange = ({
  EventEditField field,
  String label,
  String before,
  String after,
});

/// Every change in [edit], in the order the form shows them.
List<EditEventChange> editEventChangesOf(
  AppLocalizations l10n,
  EventEdit edit, {
  required String currencyCode,
}) => [
  for (final field in edit.changed)
    if ((
          before: _text(
            l10n,
            field,
            edit.before,
            currencyCode,
            edit.photosBefore.length,
          ),
          after: _text(
            l10n,
            field,
            edit.after,
            currencyCode,
            (edit.photosAfter ?? edit.photosBefore).length,
          ),
        )
        case (:final before, :final after))
      (
        field: field,
        label: editEventFieldLabel(l10n, field),
        before: before,
        // A pin that moved, or the wording inside a step, reads the same.
        after: before == after ? l10n.hostEditChangeUpdated : after,
      ),
];

String editEventFieldLabel(AppLocalizations l10n, EventEditField field) =>
    switch (field) {
      EventEditField.name => l10n.hostEditFieldName,
      EventEditField.photos => l10n.hostEditFieldPhotos,
      EventEditField.description => l10n.hostEditFieldDescription,
      EventEditField.when => l10n.hostEditFieldWhen,
      EventEditField.place => l10n.hostEditFieldPlace,
      EventEditField.directions => l10n.hostEditFieldDirections,
      EventEditField.distance => l10n.hostEditFieldDistance,
      EventEditField.pace => l10n.hostEditFieldPace,
      EventEditField.route => l10n.hostEditFieldRoute,
      EventEditField.plan => l10n.hostEditFieldPlan,
      EventEditField.included => l10n.hostEditFieldIncluded,
      EventEditField.accessibility => l10n.hostEditFieldAccessibility,
      EventEditField.womenLed => l10n.hostWomenLedTitle,
      EventEditField.price => l10n.hostEditFieldPrice,
      EventEditField.capacity => l10n.hostEditFieldCapacity,
      EventEditField.admission => l10n.hostEditFieldAdmission,
      EventEditField.cancellation => l10n.hostEditFieldCancellation,
    };

String _text(
  AppLocalizations l10n,
  EventEditField field,
  EventDraft draft,
  String currencyCode,
  int photos,
) {
  String orNone(String? value) =>
      (value ?? '').trim().isEmpty ? l10n.hostEditChangeNone : value!.trim();
  switch (field) {
    case EventEditField.name:
      return orNone(draft.name);
    case EventEditField.photos:
      return l10n.hostEditChangePhotos(count: photos);
    case EventEditField.description:
      return orNone(draft.description);
    case EventEditField.when:
      final start = editStartOf(draft);
      if (start == null) return l10n.hostEditChangeNone;
      final end = start.add(BusinessRules.eventDuration(draft.durationMinutes));
      return '${EventFormatters.shortDate(start)}, '
          '${EventFormatters.timeRange(start, end)}';
    case EventEditField.place:
      return orNone(draft.meetingPoint);
    case EventEditField.directions:
      return orNone(draft.locationDetails);
    case EventEditField.distance:
      final distance = double.tryParse((draft.distance ?? '').trim());
      return distance == null
          ? orNone(draft.distance)
          : EventFormatters.distanceKm(distance);
    case EventEditField.pace:
      return PaceLevel.values
              .where((pace) => pace.name == draft.paceName)
              .firstOrNull
              ?.label ??
          l10n.hostEditChangeNone;
    case EventEditField.route:
      return draft.routePlan == null
          ? l10n.hostEditChangeNone
          : l10n.hostEditChangeRoute;
    case EventEditField.plan:
      return draft.itinerary.isEmpty
          ? l10n.hostEditChangeNone
          : l10n.hostEventsSteps(count: draft.itinerary.length);
    case EventEditField.included:
      return orNone(draft.included);
    case EventEditField.accessibility:
      return orNone(draft.accessibility);
    case EventEditField.womenLed:
      return l10n.hostWomenLedChoice(
        choice: switch (draft.womenLed) {
          null => 'same',
          true => 'yes',
          false => 'no',
        },
      );
    case EventEditField.price:
      final price = parseMajorCurrencyAmountToMinorUnits(
        draft.price ?? '',
        currencyCode: currencyCode,
      );
      return price == null
          ? orNone(draft.price)
          : EventFormatters.priceInPaise(price, currencyCode: currencyCode);
    case EventEditField.capacity:
      return orNone(draft.capacity);
    case EventEditField.admission:
      return editAdmissionPreset(draft).title(l10n);
    case EventEditField.cancellation:
      return EventCancellationPolicy.fromJson({
        'policyId': editCancellationPolicy(draft).name,
      }).title;
  }
}
