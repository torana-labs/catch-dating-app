import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';

/// The fields a host types into while making or editing an event.
enum CreateField {
  name,
  kindName,
  distance,
  description,
  included,
  accessibility,
  bookingLink,
  price,
  places,
}

/// The highest price an event may have, in its currency's smallest coin.
final createHighestPriceMinor = createFieldLimits[CreateField.price]!.max!
    .toInt();

/// What each of them may hold, from the calls that save it.
final createFieldLimits = <CreateField, CatchFieldLimits>{
  CreateField.name: CatchContractConstraints
      .createPrivateEventSetupCallablePayloadBasicsName
      .limits,
  CreateField.kindName: CatchContractConstraints
      .updatePrivateEventDetailsCallablePayloadDetailsEventFormatValueCustomActivityLabel
      .limits
      .whenGiven,
  CreateField.distance: CatchContractConstraints
      .updatePrivateEventDetailsCallablePayloadDetailsDistanceKm
      .limits,
  CreateField.description: CatchContractConstraints
      .updatePrivateEventDetailsCallablePayloadDetailsDescription
      .limits,
  CreateField.included: CatchContractConstraints
      .createEventCallablePayloadEventFormatActivityDetailsPublicDetailsIncluded
      .limits,
  CreateField.accessibility: CatchContractConstraints
      .createEventCallablePayloadEventFormatActivityDetailsPublicDetailsAccessibility
      .limits,
  CreateField.bookingLink: CatchContractConstraints
      .updatePrivateEventDetailsCallablePayloadDetailsExternalBookingValueUrl
      .limits,
  CreateField.price: CatchContractConstraints
      .updatePrivateEventDetailsCallablePayloadDetailsAdmissionTermsPriceInPaise
      .limits,
  CreateField.places: CatchContractConstraints
      .updateEventCallablePayloadFieldsCapacityLimit
      .limits,
};
