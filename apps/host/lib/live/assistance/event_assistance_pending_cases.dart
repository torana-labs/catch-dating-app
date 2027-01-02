import 'package:catch_host_app/live/assistance/live_pending_index.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_pending_cases.g.dart';

/// Help requests whose decision has no confirmed answer yet.
@riverpod
class EventAssistancePendingCases extends _$EventAssistancePendingCases
    with LivePendingIndex<EventAssistanceCaseScope> {
  @override
  Set<EventAssistanceCaseScope> build() => start();
}
