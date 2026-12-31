import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_kernel/read_model_family.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/scoped_read_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_event_summary_reads.g.dart';

/// The first unpublished events of one live draft list, and whether more
/// follow.
class HostEventDraftWindow {
  const HostEventDraftWindow({required this.events, required this.hasMore});

  final List<PrivateEventSetupInventoryItem> events;
  final bool hasMore;
}

/// The unpublished event inventory from `hostEventSummaries`, as a
/// listener. Published events are read from `events` directly.
class HostEventSummaryReads {
  const HostEventSummaryReads(this.reader);
  final ScopedReadModelReader reader;
  static const marker = 'eventSummaryVersion';

  /// The first [limit] active unpublished events starting at or after
  /// [from], soonest first, while they are listened to: a draft saved,
  /// published or cancelled elsewhere shows at once.
  Stream<HostEventDraftWindow> watchDrafts({
    required String organizerId,
    required DateTime from,
    required int limit,
  }) => reader
      .watchWindow(
        collection: 'hostEventSummaries',
        scopeId: organizerId,
        orderField: 'startTimeMillis',
        descending: false,
        limit: limit,
        marker: marker,
        equalities: const {'status': 'active'},
        lowerInclusive: from.millisecondsSinceEpoch,
      )
      .map(
        (window) => HostEventDraftWindow(
          events: [
            for (final doc in window.documents)
              PrivateEventSetupInventoryItem.fromResponse(
                doc['row'],
              ).inSeries(doc['seriesId'] as String?),
          ],
          hasMore: window.hasMore,
        ),
      );
}

/// The signed-in manager's `hostEventSummaries` listener.
@riverpod
HostEventSummaryReads hostEventSummaryReads(Ref ref) => HostEventSummaryReads(
  ScopedReadModelReader(
    ref.watch(firebaseFirestoreProvider),
    family: hostReadModels,
    actorId: () => ref.read(firebaseAuthProvider).currentUser?.uid,
  ),
);
