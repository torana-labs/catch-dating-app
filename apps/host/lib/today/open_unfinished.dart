import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/events/series/review_series_dates.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens a draft, or the contacts of a wedding, where it stopped. Completes
/// once the host comes back from it.
Future<void> openHostUnfinished(
  BuildContext context,
  Organizer organizer,
  HostTodayUnfinished item,
) {
  Future<void> create({String? savedEventId, EventDraft? draft}) =>
      context.pushNamed<void>(
        Routes.hostCreateEventScreen.name,
        pathParameters: {'organizerId': organizer.id},
        extra: HostCreateEventRouteArguments(
          initialOrganizer: organizer,
          initialSavedEventId: savedEventId,
          initialDraft: draft,
        ),
      );
  return switch (item) {
    HostTodayPhoneDraft(:final draft) => create(draft: draft),
    HostTodayEventDraft(:final item) => create(savedEventId: item.eventId),
    HostTodayPhoneContacts(:final pile) => context.pushNamed<void>(
      Routes.hostWorkPhoneImportScreen.name,
      pathParameters: {'programId': pile.programId},
    ),
    HostTodayEventEdit(:final edit) => context.pushNamed<void>(
      Routes.hostAppEditEventScreen.name,
      pathParameters: {'organizerId': organizer.id, 'eventId': edit.eventId},
    ),
    HostTodayWeeklyDates(:final seriesId, :final dates) =>
      reviewHostSeriesDates(
        context,
        organizerId: organizer.id,
        seriesId: seriesId,
        dates: dates,
      ),
  };
}
