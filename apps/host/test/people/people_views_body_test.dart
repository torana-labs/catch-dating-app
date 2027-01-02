import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/people/automations_body.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/compose_body.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/messages_body.dart';
import 'package:catch_host_app/people/messages_filter_sheet.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/saved_group_body.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_fixtures.dart';
import 'people_test_pump.dart';

void main() {
  testWidgets('Messages is the search with its Filter button and the '
      'conversations, bold while they wait on the host', (tester) async {
    final threads = <HostMessageThread>[];
    var filters = 0;
    await pumpPeopleBody(
      tester,
      HostMessagesBody(
        state: messagesState(),
        now: peopleNow,
        onFilters: () => filters++,
        onClearFilters: () {},
        onOpenThread: threads.add,
        onSearch: (_) {},
        onRetry: () {},
        onMore: () {},
      ),
    );

    // No row of chips and no shortcut rows: the list starts at once.
    expect(find.byType(CatchChip), findsNothing);
    expect(find.text('Automatic messages'), findsNothing);
    expect(find.text('Sent messages'), findsNothing);
    expect(find.text('Clear'), findsNothing);
    expect(find.text('Zoya Merchant'), findsOneWidget);
    expect(
      find.text('Can I bring my sister? She’s visiting till Sunday'),
      findsOneWidget,
    );
    expect(find.text('7:12 PM'), findsOneWidget);

    await tester.tap(find.text('Filter'));
    await tester.tap(find.text('Zoya Merchant'));
    expect(filters, 1);
    expect(threads.single.personId, 'uid:zm');
  });

  testWidgets('filters that are on are counted on the button and head '
      'the list, with Clear', (tester) async {
    final semantics = tester.ensureSemantics();
    var cleared = 0;
    await pumpPeopleBody(
      tester,
      HostMessagesBody(
        state: HostMessagesState(
          status: HostMessagesStatus.ready,
          filter: HostMessagesFilter.unread,
          scope: HostInboxScope.event(composeEvent.id),
          scopes: HostMessagesScopes(events: [composeEvent]),
          threads: messagesState().threads,
        ),
        now: peopleNow,
        onFilters: () {},
        onClearFilters: () => cleared++,
        onOpenThread: (_) {},
        onSearch: (_) {},
        onRetry: () {},
        onMore: () {},
      ),
      size: const Size(320, 1200),
    );
    expect(
      find.descendant(
        of: find.byType(CatchSearchField),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Filter, 2 on'), findsOneWidget);
    expect(find.text('Unread · Tuesday Trivia Night'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    expect(cleared, 1);
    semantics.dispose();
  });

  testWidgets('the filter sheet lists what to show and the events, applies '
      'each choice as it is tapped, and Done closes it', (tester) async {
    final filters = <HostMessagesFilter>[];
    final scopes = <HostInboxScope?>[];
    var done = 0;
    await pumpPeopleBody(
      tester,
      HostMessagesFilterSheet(
        state: HostMessagesState(
          status: HostMessagesStatus.ready,
          filter: HostMessagesFilter.unread,
          unreadCount: 3,
          scopes: HostMessagesScopes(events: [composeEvent]),
        ),
        onFilter: filters.add,
        onScope: scopes.add,
        onDone: () => done++,
      ),
      size: const Size(390, 1000),
    );
    expect(find.text('Filter'), findsOneWidget);
    for (final label in [
      'All messages',
      'Unread · 3',
      'Today’s guests',
      'All events',
      'General inquiries',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // An event is its name over its day and time.
    final name = tester.getRect(find.text('Tuesday Trivia Night'));
    final time = tester.getRect(find.textContaining('10 Nov · 7:30'));
    expect(time.top, greaterThanOrEqualTo(name.bottom));
    expect(find.textContaining('Night ·'), findsNothing);

    bool selected(String key) => tester
        .widget<CatchMenuRow<Object?>>(find.byKey(ValueKey<String>(key)))
        .item
        .selected;
    expect(selected('host-messages-filter-unread'), isTrue);
    expect(selected('host-messages-filter-all'), isFalse);
    expect(selected('host-messages-scope-all'), isTrue);

    await tester.tap(find.text('Today’s guests'));
    await tester.tap(
      find.byKey(ValueKey('host-messages-scope-event:${composeEvent.id}')),
    );
    await tester.tap(find.text('General inquiries'));
    expect(filters, [HostMessagesFilter.tonight]);
    expect(scopes, [
      HostInboxScope.event(composeEvent.id),
      const HostInboxScope.general(),
    ]);
    expect(done, 0);
    await tester.tap(find.text('Done'));
    expect(done, 1);
  });

  testWidgets('the filters keep their name and Clear while there is no list', (
    tester,
  ) async {
    for (final state in [
      const HostMessagesState(
        status: HostMessagesStatus.error,
        filter: HostMessagesFilter.unread,
      ),
      const HostMessagesState(
        status: HostMessagesStatus.loading,
        filter: HostMessagesFilter.unread,
      ),
      const HostMessagesState(
        status: HostMessagesStatus.ready,
        scope: HostInboxScope.program('p-1'),
        program: HostMessagesProgram(title: 'Aditi and Kabir'),
      ),
    ]) {
      var cleared = 0;
      await pumpPeopleBody(
        tester,
        HostMessagesBody(
          state: state,
          now: peopleNow,
          onFilters: () {},
          onClearFilters: () => cleared++,
          onOpenThread: (_) {},
          onSearch: (_) {},
          onRetry: () {},
          onMore: () {},
        ),
      );
      expect(
        find.text(state.program?.title ?? 'Unread'),
        findsOneWidget,
        reason: '${state.status}',
      );
      await tester.tap(find.text('Clear'));
      expect(cleared, 1, reason: '${state.status}');
    }
  });

  testWidgets('one row loads more from every source, and says when that '
      'failed', (tester) async {
    var more = 0;
    Future<void> pump(HostMessagesMore sends) => pumpPeopleBody(
      tester,
      HostMessagesBody(
        state: HostMessagesState(
          status: HostMessagesStatus.ready,
          threads: messagesState().threads,
          moreCatch: HostMessagesMore.more,
          moreSends: sends,
        ),
        now: peopleNow,
        onFilters: () {},
        onClearFilters: () {},
        onOpenThread: (_) {},
        onRetry: () {},
        onMore: () => more++,
      ),
    );
    await pump(HostMessagesMore.more);
    await tester.tap(find.text('Load more conversations'));
    expect(more, 1);

    await pump(HostMessagesMore.failed);
    expect(find.text('We couldn’t load more conversations.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(more, 2);
  });

  testWidgets('an empty filter says so', (tester) async {
    await pumpPeopleBody(
      tester,
      HostMessagesBody(
        state: const HostMessagesState(
          status: HostMessagesStatus.ready,
          filter: HostMessagesFilter.tonight,
        ),
        now: peopleNow,
        onFilters: () {},
        onClearFilters: () {},
        onOpenThread: (_) {},
        onRetry: () {},
        onMore: () {},
      ),
    );
    expect(find.text('No messages about today.'), findsOneWidget);
  });

  testWidgets('Messages with none yet says who can write, with nothing to '
      'search', (tester) async {
    Future<void> pump(HostMessagesState state) => pumpPeopleBody(
      tester,
      HostMessagesBody(
        state: state,
        now: peopleNow,
        onSearch: (_) {},
        onFilters: () {},
        onClearFilters: () {},
        onOpenThread: (_) {},
        onRetry: () {},
        onMore: () {},
      ),
    );
    final search = find.byKey(const ValueKey('host-messages-search'));
    await pump(const HostMessagesState(status: HostMessagesStatus.ready));
    expect(find.text('No messages yet'), findsOneWidget);
    expect(search, findsNothing);

    // While someone searches or filters, both stay.
    await pump(
      const HostMessagesState(status: HostMessagesStatus.ready, query: 'Zoya'),
    );
    expect(find.byKey(const ValueKey('host-messages-none')), findsNothing);
    expect(search, findsOneWidget);
  });

  testWidgets('New message shows the event, who gets it with another to pick, '
      'and the message', (tester) async {
    final audiences = <HostComposeAudience>[];
    final written = <String>[];
    await pumpPeopleBody(
      tester,
      HostComposeBody(
        state: composeState,
        audience: HostComposeAudience.booked,
        message: '',
        onMessage: written.add,
        onAudience: audiences.add,
        onEvent: (_) {},
        onRetry: () {},
      ),
    );

    expect(find.text('Booked'), findsOneWidget);
    expect(find.text('79 people'), findsOneWidget);
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Doors open at 7.');
    expect(written, ['Doors open at 7.']);
    await tester.tap(find.text('Booked'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Booked and waitlist'));
    await pumpFeatureUi(tester);
    expect(audiences, [HostComposeAudience.everyone]);
  });

  testWidgets('with several events, the field picks another', (tester) async {
    final later = composeEvent.copyWith(id: 'later', name: 'Court Doubles');
    final picked = <String>[];
    await pumpPeopleBody(
      tester,
      HostComposeBody(
        state: HostComposeState(
          status: composeState.status,
          event: composeEvent,
          events: [composeEvent, later],
          booked: 79,
        ),
        audience: HostComposeAudience.booked,
        message: '',
        onMessage: (_) {},
        onAudience: (_) {},
        onEvent: (event) => picked.add(event.id),
        onRetry: () {},
      ),
    );
    await tester.tap(find.text('Tuesday Trivia Night'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Court Doubles'));
    await pumpFeatureUi(tester);
    expect(picked, ['later']);
  });

  testWidgets('a ready text is picked from a list under the message', (
    tester,
  ) async {
    final picked = <HostComposeTemplate>[];
    await pumpPeopleBody(
      tester,
      HostComposeBody(
        state: composeState,
        audience: HostComposeAudience.booked,
        message: 'Doors open at 7.',
        onMessage: (_) {},
        onAudience: (_) {},
        onEvent: (_) {},
        onTemplate: picked.add,
        onRetry: () {},
      ),
    );
    final row = find.text('Start from a ready text');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await pumpFeatureUi(tester);
    expect(find.textContaining('We are meeting at'), findsOneWidget);
    await tester.tap(find.text('Meeting point'));
    await pumpFeatureUi(tester);
    expect(picked, [HostComposeTemplate.meetingPoint]);
  });

  testWidgets('New message with no event to message about', (tester) async {
    var created = 0;
    await pumpPeopleBody(
      tester,
      HostComposeBody(
        state: const HostComposeState(status: HostComposeStatus.noEvent),
        audience: HostComposeAudience.booked,
        message: '',
        onMessage: (_) {},
        onAudience: (_) {},
        onEvent: (_) {},
        onCreateEvent: () => created++,
        onRetry: () {},
      ),
    );
    expect(find.text('No event to message about'), findsOneWidget);
    await tester.tap(find.text('Create event'));
    expect(created, 1);
  });

  testWidgets('a rule that could not be switched says so over its row', (
    tester,
  ) async {
    await pumpPeopleBody(
      tester,
      HostAutomationsBody(
        state: automationsState,
        failed: {'welcome-in': StateError('offline')},
        onWhatsapp: () {},
        onSwitch: (_, _) {},
        onAdd: () {},
        onRetry: () {},
      ),
    );
    expect(
      tester.getBottomLeft(find.byType(CatchNotice)).dy,
      lessThan(
        tester.getTopLeft(find.text('Welcome when you let someone in')).dy,
      ),
    );
  });

  testWidgets('Automatic messages starts with the reminder and the thanks, '
      'and ends with WhatsApp', (tester) async {
    final switched = <(String, bool)>[];
    final saved = <EventAutoMessages?>[];
    var whatsapp = 0;
    var add = 0;
    await pumpPeopleBody(
      tester,
      HostAutomationsBody(
        state: automationsState,
        eventMessages: eventMessagesState,
        onEventMessages: (next) => saved.add(next.autoMessages),
        onWhatsapp: () => whatsapp++,
        onSwitch: (HostFormAutomationRule rule, bool enabled) =>
            switched.add((rule.ruleId, enabled)),
        onAdd: () => add++,
        onRetry: () {},
      ),
    );

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(
      top('Around each event'),
      lessThan(top('Reminder before the start')),
    );
    expect(
      top('Reminder before the start'),
      lessThan(top('Ask how it was the morning after')),
    );
    expect(
      top('Ask how it was the morning after'),
      lessThan(top('Welcome when you let someone in')),
    );
    expect(find.text('After someone answers a form'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(
      find.text('1,204 sent this month by messages you added'),
      findsOneWidget,
    );

    await tester.tap(find.text('Reminder before the start'));
    await tester.tap(find.text('Ask how it was the morning after'));
    expect(saved, [
      const EventAutoMessages(thankYou: true, arrival: false),
      const EventAutoMessages(thankYou: false, arrival: true),
    ]);
    await tester.tap(find.text('Welcome when you let someone in'));
    expect(switched, [('welcome-in', true)]);
    await tester.ensureVisible(find.text('Messages on WhatsApp'));
    await tester.tap(find.text('Messages on WhatsApp'));
    await tester.tap(find.text('Add an automatic message'));
    expect(whatsapp, 1);
    expect(add, 1);
  });

  testWidgets('without WhatsApp the row says what it costs, and a save that '
      'was not confirmed locks the two switches', (tester) async {
    final saved = <Object>[];
    var retried = 0;
    await pumpPeopleBody(
      tester,
      HostAutomationsBody(
        state: const HostAutomationsState(
          status: HostAutomationsStatus.ready,
          whatsappOn: false,
        ),
        eventMessages: eventMessagesState,
        onEventMessages: saved.add,
        onRetryUpdate: () => retried++,
        onWhatsapp: () {},
        onSwitch: (_, _) {},
        onAdd: () {},
        onRetry: () {},
      ),
    );
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.textContaining('You pay what WhatsApp charges'), findsOne);
    await tester.tap(find.text('Reminder before the start'));
    expect(saved, isEmpty);
    await tester.tap(find.text('Save it again'));
    expect(retried, 1);
  });

  testWidgets('someone who can’t change events sees only the rules', (
    tester,
  ) async {
    await pumpPeopleBody(
      tester,
      HostAutomationsBody(
        state: automationsState,
        onWhatsapp: () {},
        onSwitch: (_, _) {},
        onAdd: () {},
        onRetry: () {},
      ),
    );
    expect(find.text('Reminder before the start'), findsNothing);
    expect(find.text('Welcome when you let someone in'), findsOneWidget);
  });

  testWidgets('a saved group shows its rules, the stepper and who matches', (
    tester,
  ) async {
    final values = <int>[];
    await pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: savedGroupState,
        atLeast: 3,
        onAtLeast: values.add,
        onOpenPerson: (_) {},
        onMorePeople: () {},
        onRetry: () {},
      ),
    );

    expect(find.text('People who'), findsOneWidget);
    expect(find.text('Came at least'), findsOneWidget);
    expect(find.text('3 times'), findsOneWidget);
    expect(find.text('Were active in the last'), findsOneWidget);
    expect(find.text('90 days'), findsOneWidget);
    expect(find.text('61 people match'), findsOneWidget);
    expect(find.text('Aanya Sharma'), findsOneWidget);

    await tester.tap(find.byIcon(CatchIcons.add));
    expect(values, [4]);
  });

  testWidgets('a group of rules lists the rest of its people on Show more', (
    tester,
  ) async {
    var more = 0;
    await pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: HostSavedGroupState(
          status: HostSavedGroupStatus.ready,
          audience: savedGroupState.audience,
          preview: savedGroupState.preview,
          moreMembers: true,
        ),
        atLeast: 3,
        onAtLeast: (_) {},
        onOpenPerson: (_) {},
        onMorePeople: () => more++,
        onRetry: () {},
      ),
    );
    await tester.ensureVisible(find.text('Show more'));
    await tester.tap(find.text('Show more'));
    expect(more, 1);
  });

  testWidgets('a group with no attendance rule says so, not "once"', (
    tester,
  ) async {
    final values = <int>[];
    await pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: HostSavedGroupState(
          status: HostSavedGroupStatus.ready,
          audience: savedGroupWithoutAttendance,
        ),
        atLeast: 0,
        onAtLeast: values.add,
        onOpenPerson: (_) {},
        onMorePeople: () {},
        onRetry: () {},
      ),
    );

    expect(find.text('not set'), findsOneWidget);
    expect(find.text('once'), findsNothing);
    await tester.tap(find.byIcon(CatchIcons.add));
    expect(values, [1]);
  });

  testWidgets('a new saved group asks for a name', (tester) async {
    await pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: const HostSavedGroupState.creating(),
        atLeast: 1,
        name: '',
        onName: (_) {},
        onAtLeast: (_) {},
        onOpenPerson: (_) {},
        onMorePeople: () {},
        onRetry: () {},
      ),
    );
    expect(find.byKey(const ValueKey('host-group-name')), findsOneWidget);
    expect(find.text('once'), findsOneWidget);
    expect(find.textContaining('people match'), findsNothing);
  });

  testWidgets('a hand-picked group lists its people with Show more', (
    tester,
  ) async {
    var more = 0;
    final opened = <String>[];
    await pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: HostSavedGroupState(
          status: HostSavedGroupStatus.ready,
          audience: handPickedGroupAudience(40),
          members: const [
            (contactId: 'p0', displayName: 'Aanya Sharma'),
            (contactId: 'p1', displayName: null),
          ],
          moreMembers: true,
        ),
        atLeast: 1,
        onAtLeast: (_) {},
        onOpenPerson: (person) => opened.add(person.contactId),
        onRetry: () {},
        onMorePeople: () => more++,
      ),
    );

    expect(find.text('Picked by hand'), findsOneWidget);
    expect(find.text('40 people'), findsOneWidget);
    expect(find.textContaining('No longer in your contacts'), findsOneWidget);
    expect(find.textContaining('people match'), findsNothing);

    await tester.tap(find.text('Aanya Sharma'));
    expect(opened, ['p0']);
    await tester.ensureVisible(
      find.byKey(const ValueKey('host-group-members-more')),
    );
    await tester.tap(find.byKey(const ValueKey('host-group-members-more')));
    expect(more, 1);
  });
}
