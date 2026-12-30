import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';

/// The organizer defaults view the server writes for [defaults].
ManagerEventSetupDefaultsView managerDefaultsViewOf(
  ManagerEventSetupDefaults defaults,
) => ManagerEventSetupDefaultsView(
  organizerId: defaults.organizerId,
  sourceCoverage: ManagerEventSetupDefaultsCoverage.complete,
  defaults: defaults,
);

/// The event setup view the server writes for [summary].
PrivateEventSetupView eventSetupViewOf(PrivateEventBasicSummary summary) =>
    PrivateEventSetupView(
      organizerId: summary.organizerId,
      eventId: summary.eventId,
      sourceCoverage: PrivateEventSetupCoverage.complete,
      summary: summary,
      setupRevision: summary.setupRevision,
    );
