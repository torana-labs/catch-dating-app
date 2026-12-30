import 'dart:async';

import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_host_app/forms/form_settings_target_section.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

void main() {
  final definition = HostFormDefinition.fromMap(const {
    'title': 'Community intake',
    'defaultTargetKind': 'organizer',
    'defaultTargetId': null,
  });

  Future<HostFormTargetController> pump(
    WidgetTester tester,
    Future<HostOfferEventTargetPage> Function(String? cursor) read, {
    VoidCallback? onNewEvent,
  }) async {
    final targets = HostFormTargetController(
      organizerId: 'org',
      accountId: 'host-one',
      currentAccountId: () => 'host-one',
      loadPage: ({required organizerId, cursor}) => read(cursor),
    );
    addTearDown(targets.dispose);
    await pumpFormsBody(
      tester,
      ListenableBuilder(
        listenable: targets,
        builder: (context, _) => CatchPageBody.screen(
          child: HostFormTargetEventList(
            targets: targets,
            definition: definition,
            onChoose: (_) {},
            onNewEvent: onNewEvent ?? () {},
          ),
        ),
      ),
    );
    unawaited(targets.refresh());
    await tester.pump();
    await tester.pump();
    return targets;
  }

  final none = find.text('No coming events');

  testWidgets('events still being read are drawn in outline', (tester) async {
    await pump(tester, (_) => Completer<HostOfferEventTargetPage>().future);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(none, findsNothing);
  });

  testWidgets('no coming events offers a new one', (tester) async {
    var created = 0;
    await pump(
      tester,
      (_) async => const HostOfferEventTargetPage([], null),
      onNewEvent: () => created++,
    );
    expect(none, findsOneWidget);
    await tester.tap(find.text('New event'));
    expect(created, 1);
  });

  testWidgets('a failed read says so, never that there are none, and reads '
      'again', (tester) async {
    var reads = 0;
    await pump(tester, (_) async {
      reads++;
      if (reads == 1) throw StateError('offline');
      return HostOfferEventTargetPage([_event('one')], null);
    });
    expect(find.text('We couldn’t load your events'), findsOneWidget);
    expect(none, findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Event one'), findsOneWidget);
  });

  testWidgets('a later page that failed keeps the events read', (tester) async {
    final targets = await pump(tester, (cursor) async {
      if (cursor != null) throw StateError('offline');
      return HostOfferEventTargetPage([_event('one')], 'next');
    });
    unawaited(targets.loadMore());
    await tester.pump();
    await tester.pump();
    expect(find.text('Event one'), findsOneWidget);
    expect(find.text('We couldn’t load more events'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}

HostOfferEventTarget _event(String id) => HostOfferEventTarget(
  eventId: id,
  name: 'Event $id',
  startTime: DateTime(2026, 12),
  timezone: 'Asia/Kolkata',
  publicationState: 'private',
  setupRevision: 1,
);
