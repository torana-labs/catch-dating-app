import 'package:catch_host_app/people/automations_body.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/compose_body.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/duplicates/duplicates_body.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/messages_body.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/saved_group_body.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_host_app/people/sends/sends_body.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_host_app/people/widgets/people_scope_body.dart';
import 'package:catch_host_app/people/widgets/removed_people_sheet.dart';
import 'package:catch_pages/chat/widgets/chat_loading_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../people/people_test_pump.dart';

/// Every page here loads as its own shapes, drawn from a made-up record. A
/// record the page can't draw would show an error instead of the page.
void main() {
  final pages = <String, Widget>{
    'person': HostPersonBody(
      state: const HostPersonState.loading(),
      onMessage: () {},
      onAddTag: () {},
      onRetry: () {},
      onRetryHistory: () {},
    ),
    'saved group': HostSavedGroupBody(
      state: const HostSavedGroupState.loading(),
      atLeast: 0,
      onAtLeast: (_) {},
      onOpenPerson: (_) {},
      onRetry: () {},
      onMorePeople: () {},
    ),
    'automatic messages': HostAutomationsBody(
      state: const HostAutomationsState(status: HostAutomationsStatus.loading),
      onWhatsapp: () {},
      onSwitch: (_, _) {},
      onAdd: () {},
      onRetry: () {},
    ),
    'duplicates': HostPeopleDuplicatesBody(
      state: const HostDuplicatesState.loading(),
      onView: (_) {},
      onMerge: (_) {},
      onDifferent: (_) {},
      onReopen: (_) {},
      onLoadMore: () {},
      onRetry: () {},
    ),
    'New message': HostComposeBody(
      state: const HostComposeState.loading(),
      organizerName: 'Lantern Lane',
      audience: HostComposeAudience.booked,
      message: TextEditingController(),
      onAudience: (_) {},
      onEvent: (_) {},
      onRetry: () {},
    ),
    'Messages': HostMessagesBody(
      state: const HostMessagesState(status: HostMessagesStatus.loading),
      now: DateTime(2026),
      onFilters: () {},
      onClearFilters: () {},
      onOpenThread: (_) {},
      onRetry: () {},
    ),
    'Sent messages': HostSendsBody(
      state: const HostSendsState(tasksStatus: HostSendsReadStatus.error),
      onChoose: () {},
      onSettings: () {},
      onOpen: (_) {},
      onLoadMore: () {},
      onOpenTask: (_) {},
      onReplan: (_) {},
      onLoadMoreTasks: () {},
      onRetry: () {},
    ),
    'removed people': HostRemovedPeopleSheet(
      removed: null,
      failed: false,
      onRestore: (_) {},
      onRetry: () {},
    ),
    'a chat': const ChatLoadingBody(),
    'the People tab': HostPeopleScopeBody(
      organizer: const HostPeopleOrganizer(scope: HostPeopleScope.loading),
      onRetry: () {},
      onSignIn: () {},
    ),
  };
  for (final MapEntry(key: name, value: page) in pages.entries) {
    testWidgets('$name loads as its own shapes', (tester) async {
      await pumpPeopleBody(tester, page, thread: page is ChatLoadingBody);
      expect(tester.takeException(), isNull);
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byType(CatchLoadingIndicator), findsNothing);
    });
  }
}
