import 'package:catch_host_app/live/assistance/live_pending_index.dart';
import 'package:catch_live/domain/event_rehearsal_help_requests.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_pending_help.g.dart';

/// Practice help requests whose decision has no confirmed answer yet.
@riverpod
class EventRehearsalPendingHelp extends _$EventRehearsalPendingHelp
    with LivePendingIndex<RehearsalHelpScope> {
  @override
  Set<RehearsalHelpScope> build() => start();
}
