import 'package:catch_host_app/live/assistance/live_pending_index.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_pending_settings.g.dart';

/// Groups whose late arrival setting has no confirmed answer yet.
@riverpod
class EventAssistancePendingSettings extends _$EventAssistancePendingSettings
    with LivePendingIndex<EventAssistanceGroupScope> {
  @override
  Set<EventAssistanceGroupScope> build() => start();
}
