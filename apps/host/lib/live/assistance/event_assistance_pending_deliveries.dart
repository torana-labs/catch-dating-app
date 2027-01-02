import 'package:catch_host_app/live/assistance/live_pending_index.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_pending_deliveries.g.dart';

/// Messages whose handoff has no confirmed answer yet.
@riverpod
class EventAssistancePendingDeliveries
    extends _$EventAssistancePendingDeliveries
    with LivePendingIndex<EventAssistanceDeliveryScope> {
  @override
  Set<EventAssistanceDeliveryScope> build() => start();
}
