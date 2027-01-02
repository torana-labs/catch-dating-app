import 'package:catch_host_app/people/conversation/conversation_drafts.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:flutter_test/flutter_test.dart';

HostConversationRoute _route(
  String key, {
  bool available = true,
  DateTime? lastInboundAt,
}) => HostConversationRoute(
  key: key,
  channel: key.startsWith('catch')
      ? HostConversationChannel.catchApp
      : HostConversationChannel.whatsapp,
  sourceId: key,
  available: available,
  lastInboundAt: lastInboundAt,
);

void main() {
  test('a reply goes where the person last wrote, if that can take one', () {
    String? reply(List<HostConversationRoute> routes) => HostConversationState(
      status: HostConversationStatus.ready,
      routes: routes,
    ).replyRoute?.key;
    final monday = DateTime(2026, 9, 7);
    final tuesday = DateTime(2026, 9, 8);
    expect(
      reply([
        _route('catch:a', lastInboundAt: monday),
        _route('whatsapp:b', lastInboundAt: tuesday),
      ]),
      'whatsapp:b',
    );
    expect(
      reply([
        _route('catch:a', lastInboundAt: monday),
        _route('whatsapp:b', lastInboundAt: tuesday, available: false),
      ]),
      'catch:a',
    );
    expect(reply([_route('catch:a'), _route('whatsapp:b')]), 'catch:a');
    expect(reply([_route('catch:a', available: false)]), isNull);
  });

  test('a photo goes to the app even when a reply goes to WhatsApp', () {
    final state = HostConversationState(
      status: HostConversationStatus.ready,
      routes: [
        _route('catch:a'),
        _route('whatsapp:b', lastInboundAt: DateTime(2026, 9, 8)),
      ],
    );
    expect(state.replyRoute?.key, 'whatsapp:b');
    expect(state.photoRoute?.key, 'catch:a');
  });

  test('a reply that failed while another conversation was open is still '
      'there, with why', () {
    final drafts = HostReplyDrafts();
    addTearDown(drafts.dispose);
    final operation = drafts.begin('a', 'See you there', route: 'app')!;
    drafts
      ..setText('a', '')
      ..finish('a', operation, failure: StateError('offline'));
    expect(drafts.text('a'), 'See you there');
    expect(drafts.failure('a'), isA<StateError>());

    drafts.begin('a', 'See you there', route: 'app');
    expect(drafts.failure('a'), isNull);
  });

  test('what was typed while a reply failed follows its words', () {
    final drafts = HostReplyDrafts();
    addTearDown(drafts.dispose);
    final operation = drafts.begin('a', 'See you there', route: 'app')!;
    drafts
      ..setText('a', 'Also, bring cash')
      ..finish('a', operation, failure: StateError('offline'));
    expect(drafts.text('a'), 'See you there\nAlso, bring cash');
  });

  test('a failed reply is tried again where it went, until it is changed', () {
    final drafts = HostReplyDrafts();
    addTearDown(drafts.dispose);
    drafts.setText('person', 'Hello');
    final operation = drafts.begin('person', 'Hello', route: 'whatsapp:b')!;
    expect(drafts.routeInUse('person'), 'whatsapp:b');
    drafts.finish('person', operation, failure: StateError('offline'));
    expect(drafts.routeInUse('person'), 'whatsapp:b');
    drafts.setText('person', 'Hello again');
    expect(drafts.routeInUse('person'), isNull);
    expect(drafts.begin('person', 'Hello', route: 'catch:a'), isNot(operation));
  });

  test(
    'retry retains its operation and duplicate activation cannot send twice',
    () {
      final drafts = HostReplyDrafts();
      addTearDown(drafts.dispose);
      const key = 'organizer/person/event';
      drafts.setText(key, 'Hello');
      final operation = drafts.begin(key, 'Hello', route: 'a')!;
      expect(drafts.begin(key, 'Hello', route: 'a'), isNull);
      drafts.finish(key, operation, failure: StateError('offline'));
      expect(drafts.text(key), 'Hello');
      expect(drafts.begin(key, 'Hello', route: 'a'), operation);
      drafts.finish(key, operation);
      expect(drafts.text(key), isEmpty);
      expect(drafts.begin(key, 'Hello', route: 'a'), isNot(operation));
    },
  );

  test('person, organizer and event drafts never overwrite one another', () {
    final drafts = HostReplyDrafts();
    addTearDown(drafts.dispose);
    final keys = [
      'org/person/event',
      'org/person/general',
      'other/person/event',
      'org/other/event',
    ];
    for (final key in keys) {
      drafts.setText(key, key);
    }
    for (final key in keys) {
      expect(drafts.text(key), key);
    }
    final operation = drafts.begin(keys.first, keys.first, route: 'a')!;
    drafts.setText(keys.first, 'New draft');
    drafts.finish(keys.first, operation);
    expect(drafts.text(keys.first), 'New draft');
    for (final key in keys.skip(1)) {
      expect(drafts.text(key), key);
    }
  });

  test('account reset and disposal invalidate pending completion', () {
    final drafts = HostReplyDrafts();
    drafts.setText('person/route', 'Hello');
    final operation = drafts.begin('person/route', 'Hello', route: 'a')!;
    drafts.clear();
    drafts.setText('person/route', 'Different account');
    drafts.finish('person/route', operation);
    expect(drafts.text('person/route'), 'Different account');
    drafts.dispose();
    expect(
      () => drafts.finish(
        'person/route',
        operation,
        failure: StateError('offline'),
      ),
      returnsNormally,
    );
  });
}
