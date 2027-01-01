import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_organizers/data/organizer_posts_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'messages_groups_controller.g.dart';

/// The group threads of one organizer, from the live send history, the words
/// of its follower updates and its events. A failed read of the words only
/// leaves them out.
@riverpod
HostGroupThreads hostGroupThreads(Ref ref, String organizerId) {
  final sends = catchAsyncStateFromAsyncValue(
    ref.watch(hostSendPagesProvider(organizerId)),
  );
  final texts = catchAsyncStateFromAsyncValue(
    ref.watch(watchOrganizerPostTextsProvider(organizerId)),
  ).value;
  final events = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventsForOrganizerProvider(organizerId)),
  ).value;
  explained(sends.error);
  final pages = sends.value;
  return HostGroupThreads(
    threads: pages == null
        ? const <HostGroupThread>[]
        : composeHostGroupThreads(
            sends: pages.items,
            postTexts: texts ?? const <String, String>{},
            events: events ?? const <Event>[],
            now: ref.read(appClockProvider).now(),
          ),
    loading: sends.isLoading,
    failed: sends.hasError,
    more: pages == null || !pages.hasMore
        ? HostMessagesMore.none
        : pages.loadingMore
        ? HostMessagesMore.loading
        : pages.nextPageError != null
        ? HostMessagesMore.failed
        : HostMessagesMore.more,
  );
}
