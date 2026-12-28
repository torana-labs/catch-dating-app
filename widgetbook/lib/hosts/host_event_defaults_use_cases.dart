import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/events/event_defaults_details_body.dart';
import 'package:catch_host_app/events/event_defaults_details_screen.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

// The text and number event defaults editor: usual length, time zone and
// venue, offers, and payment suggestions, opened from Event defaults.

const _path = '[P1 product surfaces]/Host/Organizer';

@widgetbook.UseCase(
  name: 'Owner edits the defaults',
  type: HostEventDefaultsDetailsBody,
  path: _path,
)
Widget hostEventDefaultsDetailsBodyUseCase(BuildContext context) =>
    HostEventDefaultsDetailsBody(
      state: const HostEventDefaultsState(
        status: HostEventDefaultsStatus.ready,
        preferences: ManagerEventSetupPreferences(
          timezone: 'Asia/Kolkata',
          usualDurationMinutes: 120,
          offerValidityMinutes: 1440,
          collectionPreference: EventCollectionPreference.reusablePage,
          currency: 'INR',
          offerMessageTemplate: 'Your place is held for a day.',
          paymentInstructions: 'Pay on the page, then show the receipt.',
        ),
        collectionMethods: OrganizerCollectionMethods(
          paymentLink: PaymentLink.on('https://pay.example.com/sea-face'),
        ),
      ),
      onChange: (_) {},
      onCollectionMethods: (_) {},
      onRetry: () {},
    );

@widgetbook.UseCase(
  name: 'A usual venue among saved places',
  type: HostEventDefaultsDetailsBody,
  path: _path,
)
Widget hostEventDefaultsDetailsBodyVenueUseCase(BuildContext context) =>
    HostEventDefaultsDetailsBody(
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
  type: HostEventDefaultsDetailsBody,
  path: _path,
)
Widget hostEventDefaultsDetailsBodySavingUseCase(BuildContext context) =>
    HostEventDefaultsDetailsBody(
      state: const HostEventDefaultsState(
        status: HostEventDefaultsStatus.ready,
        preferences: ManagerEventSetupPreferences(usualDurationMinutes: 90),
      ),
      onRetry: () {},
    );

@widgetbook.UseCase(
  name: 'Before the defaults load',
  type: HostEventDefaultsDetailsScreen,
  path: _path,
)
Widget hostEventDefaultsDetailsScreenUseCase(BuildContext context) =>
    ProviderScope(
      overrides: [uidProvider.overrideWith((ref) => Stream.value(null))],
      child: HostEventDefaultsDetailsScreen(
        organizerId: HostOperationsFixtures.primaryOrganizer.id,
        onChange: (_) {},
        onCollectionMethods: (_) {},
      ),
    );
