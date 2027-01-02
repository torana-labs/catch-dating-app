import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_pending_notice.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/events/widgets/event_defaults_field.dart';
import 'package:catch_host_app/organizer/edit/demand_amount_field.dart';
import 'package:catch_host_app/organizer/payment_detail_field.dart';
import 'package:catch_host_app/organizer/payment_details_section.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/currency_field.dart';
import 'package:catch_platform/forms/time_zone_field.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

// Event defaults, and the payment details beside them on Getting paid.

const _path = '[P1 product surfaces]/Host/Organizer';

@widgetbook.UseCase(
  name: 'An owner’s payment details',
  type: OrganizerPaymentDetailsSectionList,
  path: _path,
)
Widget organizerPaymentDetailsUseCase(BuildContext context) =>
    CatchPageBody.screen(
      child: OrganizerPaymentDetailsSectionList(
        state: const HostEventDefaultsState(
          status: HostEventDefaultsStatus.ready,
          preferences: ManagerEventSetupPreferences(
            collectionPreference: EventCollectionPreference.reusablePage,
            currency: 'INR',
            paymentInstructions: 'Pay on the page, then show the receipt.',
          ),
          collectionMethods: OrganizerCollectionMethods(
            paymentLink: PaymentLink.on('https://pay.example.com/sea-face'),
          ),
        ),
        onChange: (_) {},
        onCollectionMethods: (_) {},
        onRetry: () {},
      ),
    );

@widgetbook.UseCase(
  name: 'A usual venue among saved places',
  type: HostEventDefaultsBody,
  path: _path,
)
Widget hostEventDefaultsBodyVenueUseCase(BuildContext context) =>
    HostEventDefaultsBody(
      state: const HostEventDefaultsState(
        status: HostEventDefaultsStatus.ready,
        preferences: ManagerEventSetupPreferences(preferredVenueId: 'mill'),
      ),
      venues: [
        for (final (id, name) in [
          ('mill', 'Mill Hall'),
          ('pier', 'Pier Court'),
        ])
          OrganizerEventVenue(
            organizerId: HostOperationsFixtures.primaryOrganizer.id,
            venueId: id,
            label: name,
            meetingLocation: EventMeetingLocation(
              name: name,
              latitude: 19.05,
              longitude: 72.83,
            ),
            status: OrganizerEventVenueStatus.active,
          ),
      ],
      onChange: (_) {},
      onRetry: () {},
    );

@widgetbook.UseCase(
  name: 'A save on its way',
  type: HostEventDefaultsBody,
  path: _path,
)
Widget hostEventDefaultsBodySavingUseCase(BuildContext context) =>
    HostEventDefaultsBody(
      state: const HostEventDefaultsState(
        status: HostEventDefaultsStatus.ready,
        preferences: ManagerEventSetupPreferences(usualDurationMinutes: 90),
      ),
      onRetry: () {},
    );

@widgetbook.UseCase(
  name: 'Before the details load',
  type: OrganizerPaymentDetailsSection,
  path: _path,
)
Widget organizerPaymentDetailsLoadingUseCase(BuildContext context) =>
    ProviderScope(
      overrides: [uidProvider.overrideWith((ref) => Stream.value(null))],
      child: CatchPageBody.screen(
        child: OrganizerPaymentDetailsSection(
          organizerId: HostOperationsFixtures.primaryOrganizer.id,
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'A change not confirmed',
  type: HostEventDefaultsPendingNotice,
  path: _path,
)
Widget hostEventDefaultsPendingNotice(BuildContext context) =>
    CatchPageBody.screen(child: HostEventDefaultsPendingNotice(onRetry: () {}));

@widgetbook.UseCase(
  name: 'A starting price',
  type: HostEventDefaultPriceField,
  path: _path,
)
Widget hostEventDefaultPriceField(BuildContext context) => CatchPageBody.screen(
  child: HostEventDefaultPriceField(
    preferences: const ManagerEventSetupPreferences(startingPriceMinor: 49900),
    currency: 'INR',
    onChange: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'How much demand adds each time',
  type: HostDemandAmountField,
  path: _path,
)
Widget hostDemandAmountField(BuildContext context) => CatchPageBody.screen(
  child: CatchFormScope(
    limits: {
      HostDemandAmountField: CatchContractConstraints
          .createOrganizerCallablePayloadHostDefaultsEventPolicyDynamicPricingStepInPaise
          .limits,
    },
    child: HostDemandAmountField(
      field: HostDemandAmountField,
      label: 'Raise the price by',
      amount: 25000,
      currency: 'INR',
      onSave: (_) {},
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Typed and not saved yet',
  type: HostPaymentDetailField,
  path: _path,
)
Widget hostPaymentDetailField(BuildContext context) => CatchPageBody.screen(
  child: HostPaymentDetailField(
    field: null,
    label: 'UPI ID',
    mode: CatchTextFieldMode.email,
    value: 'lantern@example',
    typed: 'lantern@examplebank',
    onType: (_) {},
    onSave: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'Thirty places',
  type: HostEventDefaultPlacesField,
  path: _path,
)
Widget hostEventDefaultPlacesField(BuildContext context) =>
    CatchPageBody.screen(
      child: HostEventDefaultPlacesField(
        preferences: const ManagerEventSetupPreferences(places: 30),
        onChange: (_) {},
      ),
    );

@widgetbook.UseCase(
  name: 'Words for an offer',
  type: HostEventDefaultMessageField,
  path: _path,
)
Widget hostEventDefaultMessageField(BuildContext context) =>
    CatchPageBody.screen(
      child: HostEventDefaultMessageField(
        preferences: const ManagerEventSetupPreferences(
          offerMessageTemplate: 'A place is yours if you want it.',
        ),
        onChange: (_) {},
      ),
    );

@widgetbook.UseCase(
  name: 'The currencies the app supports',
  type: CurrencyField,
  path: _path,
)
Widget currencyField(BuildContext context) => CatchPageBody.screen(
  child: CurrencyField(label: 'Currency', value: 'INR', onChanged: (_) {}),
);

@widgetbook.UseCase(
  name: 'The time zones by their cities',
  type: TimeZoneField,
  path: _path,
)
Widget timeZoneField(BuildContext context) => CatchPageBody.screen(
  child: TimeZoneField(
    label: 'Time zone',
    value: 'Asia/Kolkata',
    on: DateTime(2026, 12, 12),
    onChanged: (_) {},
  ),
);
