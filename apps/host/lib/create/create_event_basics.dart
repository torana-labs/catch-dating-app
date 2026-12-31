import 'package:catch_events/data/manager_event_setup_defaults_view.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/private_event_draft_restore.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/error_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// [draft]'s basics in the city, market and timezone the organizer's event
/// defaults name.
Future<PrivateEventBasics> readCreateBasics(
  Ref ref,
  Organizer organizer,
  EventDraft draft,
) async {
  var cityId = organizer.locationCityId;
  var marketId = organizer.locationMarketId;
  String? timezone;
  try {
    final defaults = await firstCompleteDefaultsView(
      ref.read(hostEventSetupDefaultViewReadsProvider).watch(organizer.id),
    );
    if (defaults.cityId != null && defaults.marketId != null) {
      cityId = defaults.cityId!;
      marketId = defaults.marketId!;
    }
    timezone = defaults.timezone;
  } on Object catch (error, stackTrace) {
    // Without the defaults view the organizer's own city stands in.
    app_ops.logAppError(
      error,
      stackTrace: stackTrace,
      context: const app_ops.AppErrorContext(
        operation: app_ops.AppOperation.ui,
        action: 'read organizer defaults for a new event',
        resource: 'organizer_event_defaults',
      ),
      logError: ref.read(errorLoggerProvider),
    );
  }
  return createBasicsFor(
    draft,
    cityId: cityId,
    marketId: marketId,
    timezone: timezone ?? organizer.hostDefaults.timezone,
  );
}

/// The update that gives [event] the name, date and start in [basics]; null
/// when it has them already.
PrivateEventBasicsUpdateRequest? createBasicsUpdate(
  PrivateEventBasicSummary? event,
  PrivateEventBasics basics,
) {
  if (event == null ||
      (event.name == basics.name &&
          event.localDate == basics.localDate &&
          event.localStartTime == basics.localStartTime)) {
    return null;
  }
  return PrivateEventBasicsUpdateRequest(
    organizerId: event.organizerId,
    eventId: event.eventId,
    requestId: newPrivateEventRequestId(),
    expectedSetupRevision: event.setupRevision,
    basics: PrivateEventBasics(
      name: basics.name,
      city: EventSetupValue.set(event.city),
      localDate: basics.localDate,
      localStartTime: basics.localStartTime,
      timezone: EventSetupValue.set(event.timezone),
    ),
  );
}
