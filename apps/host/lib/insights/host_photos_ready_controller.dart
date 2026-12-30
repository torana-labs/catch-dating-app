import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_photos_ready_controller.g.dart';

/// Whether the host can tell guests the photos are ready, when they did, and
/// telling them. The server tells each guest once, so pressing it twice is
/// safe.
@riverpod
class HostPhotosReadyController extends _$HostPhotosReadyController {
  static final tellMutation = Mutation<void>();

  @override
  Future<EventPhotosReadyNotice> build(String eventId) => ref
      .watch(eventHostPhotosRepositoryProvider)
      .photosReady(eventId, send: false);

  /// Answers how many guests heard for the first time.
  Future<int> tell() async {
    final notice = await ref
        .read(eventHostPhotosRepositoryProvider)
        .photosReady(eventId, send: true);
    if (ref.mounted) state = AsyncData(notice);
    return notice.newlyTold;
  }
}
