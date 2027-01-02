import 'package:catch_host_app/live/assistance/live_pending_index.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_reviews.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_pending_deliveries.g.dart';

/// Practice messages whose handoff has no confirmed answer yet.
@riverpod
class EventRehearsalPendingDeliveries extends _$EventRehearsalPendingDeliveries
    with LivePendingIndex<RehearsalDeliveryScope> {
  @override
  Set<RehearsalDeliveryScope> build() => start();
}
