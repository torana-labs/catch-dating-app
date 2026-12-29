import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_team_link_view_model.g.dart';

/// The event a team link names, or null when it is gone. The link names no
/// organizer, and the event's page needs one.
@riverpod
Future<Event?> eventTeamLink(Ref ref, String eventId) =>
    ref.watch(eventRepositoryProvider).fetchEvent(eventId);
