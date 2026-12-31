import 'dart:async';

import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_connections/domain/match.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_screen.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _Contacts extends Fake implements HostContactsRepository {}

class _Commands extends HostPeopleCommands {
  _Commands() : super(_Contacts());

  @override
  Future<String> startConversation({
    required String organizerId,
    required String contactId,
  }) async => 'thread-1';
}

void main() {
  testWidgets('messaging a person opens their conversation, even when nothing '
      'else reads it', (tester) async {
    final conversation = StreamController<Match?>();
    addTearDown(conversation.close);
    late BuildContext page;
    Uri? opened;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) {
            page = context;
            return const SizedBox();
          },
        ),
        GoRoute(
          path: '/messages',
          name: Routes.hostInboxScreen.name,
          builder: (_, state) {
            opened = state.uri;
            return const SizedBox();
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostPeopleCommandsProvider.overrideWithValue(_Commands()),
          matchStreamProvider(
            'thread-1',
          ).overrideWith((ref) => conversation.stream),
        ],
        child: WidgetsApp.router(
          color: const Color(0xFF000000),
          routerConfig: router,
        ),
      ),
    );

    unawaited(
      messageHostPerson(page, organizerId: 'org-1', contactId: 'person-1'),
    );
    await tester.pump();
    await tester.pump();
    expect(opened, isNull);
    conversation.add(null);
    await pumpFeatureUi(tester);
    expect(opened?.queryParameters, {
      'organizerId': 'org-1',
      'threadId': 'thread-1',
      'scope': 'general',
    });
  });
}
