import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/people/automations_body.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/compose_body.dart';
import 'package:catch_host_app/people/compose_screen.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/messages_body.dart';
import 'package:catch_host_app/people/messages_filter_sheet.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/saved_group_body.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
        onNewMessage: () {},
      ),
    );

    // No row of chips and no shortcut rows: the list starts at once.
    expect(find.byType(CatchChip), findsNothing);
    expect(find.text('Automatic messages'), findsNothing);
    expect(find.text('Sends'), findsNothing);
    expect(
      find.byKey(const ValueKey('host-messages-filters-on')),
      findsNothing,
    );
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

  testWidgets('filters that are on are counted on the button and named on '
      'one line with Clear', (tester) async {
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
        onNewMessage: () {},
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
    expect(find.text('Showing'), findsOneWidget);
    expect(find.text('Unread · Tuesday Trivia Night'), findsOneWidget);
    // The word ends on the page's content edge, in a full touch target, and
    // the line sits one tight gap from the field and from the list.
    final clear = find.byKey(const ValueKey('host-messages-filters-clear'));
    expect(
      tester.getRect(find.text('Clear')).right,
      moreOrLessEquals(
        320 - GeneratedCatchLayoutTokens.gutterCompact,
        epsilon: 0.5,
      ),
    );
    expect(tester.getSize(clear).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(clear).height, greaterThanOrEqualTo(44));
    final names = tester.getRect(find.text('Unread · Tuesday Trivia Night'));
    final next = tester.getRect(
      find.byKey(const ValueKey('host-message-uid:zm')),
    );
    expect(
      names.top - tester.getRect(find.byType(CatchSearchField)).bottom,
      moreOrLessEquals(CatchSpacing.s4, epsilon: 1.5),
    );
    expect(
      next.top - names.bottom,
      moreOrLessEquals(CatchSpacing.s4, epsilon: 1.5),
    );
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
    expect(find.text('Filter messages'), findsOneWidget);
    for (final label in [
      'All messages',
      'Unread · 3',
      'Tonight’s guests',
      'All events',
      'General inquiries',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // An event is its name over its day and time.
    final name = tester.getRect(find.text('Tuesday Trivia Night'));
    final time = tester.getRect(find.textContaining('10 Nov · 7:30 PM'));
    expect(time.top, greaterThanOrEqualTo(name.bottom));
    expect(find.textContaining('Night ·'), findsNothing);

    bool selected(String key) => tester
        .widget<CatchMenuRow<Object?>>(find.byKey(ValueKey<String>(key)))
        .item
        .selected;
    expect(selected('host-messages-filter-unread'), isTrue);
    expect(selected('host-messages-filter-all'), isFalse);
    expect(selected('host-messages-scope-all'), isTrue);

    await tester.tap(find.text('Tonight’s guests'));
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
        onNewMessage: () {},
      ),
    );
    expect(find.text('No messages match these filters'), findsOneWidget);
  });

  testWidgets('Messages says nothing is here only once every source was '
      'read', (tester) async {
    Future<({List<String> calls})> pump(HostMessagesState state) async {
      final calls = <String>[];
      await pumpPeopleBody(
        tester,
        HostMessagesBody(
          state: state,
          now: peopleNow,
          onFilters: () {},
          onClearFilters: () => calls.add('clear'),
          onOpenThread: (_) {},
          onSearch: (query) => calls.add('search:$query'),
          onRetry: () => calls.add('retry'),
          onNewMessage: () => calls.add('new'),
          onMoreCatch: () => calls.add('catch'),
          onMoreWhatsapp: () => calls.add('whatsapp'),
          onMoreSends: () => calls.add('sends'),
        ),
      );
      return (calls: calls);
    }

    const ready = HostMessagesStatus.ready;
    // A failed source, a source still read and one with more to read.
    var seen = await pump(
      const HostMessagesState(
        status: ready,
        partial: true,
        partialFailed: true,
      ),
    );
    expect(find.text('No messages yet'), findsNothing);
    expect(find.text('We couldn’t load your messages'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(seen.calls, ['retry']);

    await pump(
      const HostMessagesState(
        status: ready,
        partial: true,
        partialLoading: true,
      ),
    );
    expect(find.text('No messages yet'), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);

    seen = await pump(
      const HostMessagesState(
        status: ready,
        partial: true,
        moreWhatsapp: HostMessagesMore.more,
      ),
    );
    expect(find.text('No messages yet'), findsNothing);
    await tester.tap(find.text('Keep looking'));
    expect(seen.calls, ['whatsapp']);

    // All read: a first message, a search to clear, or nothing waiting.
    seen = await pump(const HostMessagesState(status: ready));
    expect(find.text('No messages yet'), findsOneWidget);
    expect(find.byType(CatchSearchField), findsNothing);
    await tester.tap(find.text('New message'));
    expect(seen.calls, ['new']);

    seen = await pump(const HostMessagesState(status: ready, query: 'supper'));
    expect(find.text('No messages match “supper”'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    expect(seen.calls, ['search:']);

    await pump(
      const HostMessagesState(status: ready, filter: HostMessagesFilter.unread),
    );
    expect(find.text('Nothing waiting on you'), findsOneWidget);
  });

  testWidgets('Compose shows who it is from, the audience with Change, the '
      'message and the event', (tester) async {
    final audiences = <HostComposeAudience>[];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpPeopleBody(
      tester,
      HostComposeBody(
        state: composeState,
        organizerName: 'Lantern Lane',
        audience: HostComposeAudience.booked,
        message: controller,
        onAudience: audiences.add,
        onEvent: (_) {},
        onRetry: () {},
        onNewEvent: () {},
      ),
    );

    expect(find.text('From Lantern Lane on ${Brand.name}'), findsOneWidget);
    expect(find.text('New message'), findsOneWidget);
    expect(find.text('Booked'), findsOneWidget);
    expect(find.text('79 people'), findsOneWidget);
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    expect(find.text('Event'), findsOneWidget);

    await tester.tap(find.text('Change'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Booked and waitlist'));
    await pumpFeatureUi(tester);
    expect(audiences, [HostComposeAudience.everyone]);
  });

  testWidgets('Compose with no event to message about', (tester) async {
    var newEvents = 0;
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpPeopleBody(
      tester,
      HostComposeBody(
        state: const HostComposeState(status: HostComposeStatus.noEvent),
        organizerName: 'Lantern Lane',
        audience: HostComposeAudience.booked,
        message: controller,
        onAudience: (_) {},
        onEvent: (_) {},
        onRetry: () {},
        onNewEvent: () => newEvents++,
      ),
    );
    expect(find.text('Create an event first'), findsOneWidget);
    await tester.tap(find.text('New event'));
    expect(newEvents, 1);
  });

  testWidgets('Compose with nobody to reach offers another group, once', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final audiences = <HostComposeAudience>[];
    await pumpPeopleBody(
      tester,
      HostComposeBody(
        state: HostComposeState(
          status: HostComposeStatus.ready,
          events: [composeEvent],
          event: composeEvent,
          waitlisted: 5,
        ),
        organizerName: 'Lantern Lane',
        audience: HostComposeAudience.booked,
        message: controller,
        onAudience: audiences.add,
        onEvent: (_) {},
        onRetry: () {},
        onNewEvent: () {},
      ),
    );
    expect(
      find.text('Nobody in this group can get messages yet'),
      findsOneWidget,
    );
    expect(find.text('Change'), findsNothing);
    await tester.tap(find.text('Change group'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Waitlist'));
    await pumpFeatureUi(tester);
    expect(audiences, [HostComposeAudience.waitlist]);
  });

  testWidgets('Compose with no organizer says so and never loads forever', (
    tester,
  ) async {
    Future<void> pump(HostPeopleOrganizer organizer) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            hostPeopleOrganizerProvider(null).overrideWithValue(organizer),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HostComposeScreen(now: peopleNow),
          ),
        ),
      );
      await pumpFeatureUi(tester);
    }

    await pump(
      const HostPeopleOrganizer(
        scope: HostPeopleScope.noOrganizer,
        uid: 'host',
      ),
    );
    expect(find.byType(CatchSkeleton), findsNothing);
    expect(find.text('Create organizer'), findsOneWidget);

    await pump(const HostPeopleOrganizer(scope: HostPeopleScope.signedOut));
    expect(find.byType(CatchSkeleton), findsNothing);
    expect(find.text('Sign in'), findsOneWidget);

    await pump(
      HostPeopleOrganizer(
        scope: HostPeopleScope.error,
        error: StateError('offline'),
      ),
    );
    expect(find.text('Try again'), findsOneWidget);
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
    expect(top('Around each event'), lessThan(top('Reminder the day before')));
    expect(
      top('Reminder the day before'),
      lessThan(top('Thanks the morning after')),
    );
    expect(
      top('Thanks the morning after'),
      lessThan(top('Welcome when you let someone in')),
    );
    expect(find.text('Keeping people coming'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(
      find.text('1,204 sent this month by messages you added'),
      findsOneWidget,
    );

    await tester.tap(find.text('Reminder the day before'));
    await tester.tap(find.text('Thanks the morning after'));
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
    await tester.tap(find.text('Reminder the day before'));
    expect(saved, isEmpty);
    await tester.tap(find.text('Retry previous defaults save'));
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
    expect(find.text('Reminder the day before'), findsNothing);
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
        onRetry: () {},
        onAddPeople: () {},
        rulesFocus: FocusNode(),
      ),
    );

    expect(find.text('People who'), findsOneWidget);
    expect(find.text('At least'), findsOneWidget);
    expect(find.text('3 times'), findsOneWidget);
    expect(find.text('In the last'), findsOneWidget);
    expect(find.text('90 days'), findsOneWidget);
    expect(find.text('61 people match'), findsOneWidget);
    expect(find.text('Aanya Sharma'), findsOneWidget);

    await tester.tap(find.byIcon(CatchIcons.add));
    expect(values, [4]);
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
        onRetry: () {},
        onAddPeople: () {},
        rulesFocus: FocusNode(),
      ),
    );

    expect(find.text('not set'), findsOneWidget);
    expect(find.text('once'), findsNothing);
    await tester.tap(find.byIcon(CatchIcons.add));
    expect(values, [1]);
  });

  testWidgets('a new saved group asks for a name', (tester) async {
    final name = TextEditingController();
    addTearDown(name.dispose);
    await pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: const HostSavedGroupState.creating(),
        atLeast: 1,
        name: name,
        onAtLeast: (_) {},
        onOpenPerson: (_) {},
        onRetry: () {},
        onAddPeople: () {},
        rulesFocus: FocusNode(),
      ),
    );
    expect(find.byKey(const ValueKey('host-group-name')), findsOneWidget);
    expect(find.text('once'), findsOneWidget);
    expect(find.textContaining('people match'), findsNothing);
  });

  testWidgets('a group with nobody in it says so with its way in, and a list '
      'that failed never looks empty', (tester) async {
    final rules = FocusNode();
    addTearDown(rules.dispose);
    var added = 0;
    var retried = 0;
    Future<void> show(HostSavedGroupState state) => pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: state,
        atLeast: 3,
        onAtLeast: (_) {},
        onOpenPerson: (_) {},
        onRetry: () => retried += 1,
        onAddPeople: () => added += 1,
        rulesFocus: rules,
      ),
    );

    await show(
      HostSavedGroupState(
        status: HostSavedGroupStatus.ready,
        audience: handPickedGroupAudience(0),
        members: const [],
      ),
    );
    expect(find.text('Nobody in this group yet'), findsOneWidget);
    await tester.tap(find.text('Add people'));
    expect(added, 1);

    await show(
      HostSavedGroupState(
        status: HostSavedGroupStatus.ready,
        audience: handPickedGroupAudience(40),
        membersFailed: true,
      ),
    );
    expect(find.text('Nobody in this group yet'), findsNothing);
    expect(find.text('We couldn’t load this group'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    await show(
      HostSavedGroupState(
        status: HostSavedGroupStatus.ready,
        audience: savedGroupAudience,
        preview: HostSavedAudiencePreview(
          audience: savedGroupAudience,
          matchCount: 0,
          reachSummary: const HostAudienceReachSummary(
            inCatch: 0,
            automatic: 0,
            byHand: 0,
            unavailable: 0,
          ),
          sample: const [],
          evaluatedAt: peopleNow,
        ),
      ),
    );
    expect(find.text('Nobody matches yet'), findsOneWidget);
    await tester.tap(find.text('Change rules'));
    await tester.pump();
    expect(rules.hasFocus, isTrue);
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
        onMoreMembers: () => more++,
        onAddPeople: () {},
        rulesFocus: FocusNode(),
      ),
    );

    expect(find.text('Picked by hand'), findsOneWidget);
    expect(find.text('40 people'), findsOneWidget);
    expect(find.text('No longer in your contacts'), findsOneWidget);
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
