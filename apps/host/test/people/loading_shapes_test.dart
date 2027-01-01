import 'package:catch_host_app/people/automations_body.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/duplicates/duplicates_body.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/saved_group_body.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_host_app/people/widgets/people_scope_body.dart';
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
    'the People tab': HostPeopleScopeBody(
      organizer: const HostPeopleOrganizer(scope: HostPeopleScope.loading),
      onRetry: () {},
      onSignIn: () {},
    ),
  };
  for (final MapEntry(key: name, value: page) in pages.entries) {
    testWidgets('$name loads as its own shapes', (tester) async {
      await pumpPeopleBody(tester, page);
      expect(tester.takeException(), isNull);
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byType(CatchLoadingIndicator), findsNothing);
    });
  }
}
