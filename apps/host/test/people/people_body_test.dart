import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_desktop_body.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/people/people_fixtures.dart';
import 'people_test_pump.dart';

class _Calls {
  final people = <HostAudienceContact>[];
  final searches = <String>[];
  int filters = 0;
  int more = 0;
  int retry = 0;
  int clear = 0;
  final ways = <String>[];
  int message = 0;
  int tag = 0;
}

Future<_Calls> _pumpPhone(WidgetTester tester, HostPeopleState state) async {
  final calls = _Calls();
  await pumpPeopleBody(
    tester,
    HostPeopleBody(
      state: state,
      onSearch: calls.searches.add,
      onFilters: () => calls.filters++,
      onOpenPerson: calls.people.add,
      onLoadMore: () => calls.more++,
      onRetry: () => calls.retry++,
      onClearFilters: () => calls.clear++,
      onAddPerson: () => calls.ways.add('add'),
      onShareForm: () => calls.ways.add('form'),
      onCreateEvent: () => calls.ways.add('event'),
    ),
  );
  return calls;
}

void main() {
  testWidgets('the phone list shows the search with its Filter button, the '
      'kicker and the rows with their badges, and no pills of its own', (
    tester,
  ) async {
    final calls = await _pumpPhone(tester, peopleState());

    // The People screen's header owns the views.
    expect(
      find.byWidgetPredicate((widget) => widget is CatchPageTabBar),
      findsNothing,
    );
    expect(find.text('Messages'), findsNothing);
    expect(find.byType(CatchRail), findsNothing);
    expect(find.text('Trivia regulars'), findsNothing);
    expect(find.text('Search 1,284 people'), findsOneWidget);
    expect(find.text('1,284 people, most recent first'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('6 nights · last on Tue 20 Oct'), findsOneWidget);
    expect(find.text('No nights yet'), findsNWidgets(2));
    expect(find.text('Regular'), findsNWidgets(2));

    await tester.tap(find.text('Filter'));
    await tester.enterText(find.byType(EditableText), 'Kabir');
    await tester.tap(find.text('Rhea Kapoor'));
    await tester.ensureVisible(find.text('Show more'));
    await tester.tap(find.text('Show more'));

    expect(calls.filters, 1);
    expect(calls.searches, ['Kabir']);
    expect(calls.people.single.contactId, 'rk');
    expect(calls.more, 1);
  });

  testWidgets('a next page that failed says so, with another try', (
    tester,
  ) async {
    final calls = await _pumpPhone(
      tester,
      HostPeopleState(
        status: HostPeopleStatus.ready,
        people: peopleContacts,
        canLoadMore: true,
        loadMoreError: StateError('offline'),
      ),
    );
    expect(find.text('We couldn’t load more people'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    expect(calls.more, 1);
  });

  testWidgets('a filter names itself in the kicker', (tester) async {
    await _pumpPhone(
      tester,
      peopleState(
        filter: HostPeopleFilter.regulars,
        people: peopleContacts.take(1).toList(),
      ),
    );
    expect(
      find.text('1,284 people, most recent first · Regulars'),
      findsOneWidget,
    );
  });

  testWidgets('loading, error and empty', (tester) async {
    var calls = await _pumpPhone(
      tester,
      peopleState(status: HostPeopleStatus.error),
    );
    expect(find.text('We couldn’t load your people'), findsOneWidget);
    expect(find.text('Nobody here yet'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);

    await _pumpPhone(tester, peopleState(status: HostPeopleStatus.loading));
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.byType(CatchLoadingIndicator), findsNothing);
    expect(find.text('Nobody here yet'), findsNothing);

    // A first visit offers three ways to start, and nothing to search.
    calls = await _pumpPhone(tester, peopleState(people: const []));
    expect(find.text('Nobody here yet'), findsOneWidget);
    expect(find.byType(CatchSearchField), findsNothing);
    for (final way in ['add', 'form', 'event']) {
      final row = find.byKey(ValueKey('host-people-way-$way'));
      await tester.ensureVisible(row);
      await tester.tap(row);
    }
    expect(calls.ways, ['add', 'form', 'event']);
  });

  testWidgets('a search with no match keeps the field and its focus, and '
      'clears from the message', (tester) async {
    await _pumpPhone(tester, peopleState());
    await tester.showKeyboard(find.byType(EditableText));
    await tester.pump();
    final calls = await _pumpPhone(
      tester,
      peopleState(search: 'Kabir', people: const []),
    );
    expect(find.text('Nobody matches “Kabir”'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    await tester.tap(find.text('Clear search'));
    expect(calls.searches, ['']);
  });

  testWidgets('a wide screen never says nobody is picked while the list '
      'loads or after it failed', (tester) async {
    Future<_Calls> pump(HostPeopleState state) async {
      final calls = _Calls();
      await pumpPeopleBody(
        tester,
        HostPeopleDesktopBody(
          state: state,
          person: null,
          selectedContactId: null,
          onSearch: (_) {},
          onFilters: () {},
          onSelectPerson: (_) {},
          onMessagePerson: () {},
          onAddTag: () {},
          onLoadMore: () {},
          onRetry: () => calls.retry++,
          onRetryPersonHistory: () {},
          onRetryPerson: () {},
          onRetryPersonCalls: () {},
          onClearFilters: () {},
          onShareForm: () {},
          onCreateEvent: () {},
        ),
        size: peopleDesktop,
      );
      return calls;
    }

    const pick = 'Pick someone to see them here';
    await pump(peopleState(status: HostPeopleStatus.loading));
    expect(find.text(pick), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);

    final calls = await pump(peopleState(status: HostPeopleStatus.error));
    expect(find.text(pick), findsNothing);
    expect(find.text('We couldn’t load your people'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);

    await pump(peopleState());
    expect(find.text(pick), findsOneWidget);

    // Filters that match nobody leave nobody to pick.
    await pump(peopleFilteredState(people: const []));
    expect(find.text('Nobody matches these filters'), findsOneWidget);
    expect(find.text(pick), findsNothing);
  });

  testWidgets('desktop puts the list pane beside the selected person', (
    tester,
  ) async {
    final calls = _Calls();
    var filters = 0;
    await pumpPeopleBody(
      tester,
      HostPeopleDesktopBody(
        state: peopleState(),
        person: personState(),
        selectedContactId: 'rk',
        onSearch: calls.searches.add,
        onFilters: () => filters++,
        onSelectPerson: calls.people.add,
        onMessagePerson: () => calls.message++,
        onAddTag: () => calls.tag++,
        onLoadMore: () => calls.more++,
        onRetry: () => calls.retry++,
        onRetryPersonHistory: () {},
        onRetryPerson: () => calls.retry++,
        onClearFilters: () {},
        onShareForm: () {},
        onCreateEvent: () {},
        onRetryPersonCalls: () {},
      ),
      size: peopleDesktop,
    );

    // The list pane has no header of its own: the screen's carries People.
    expect(find.byType(CatchPaneHeader), findsOneWidget);
    expect(find.text('1,284 people, most recent first'), findsOneWidget);
    expect(find.text('Search 1,284 people'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsWidgets);
    expect(find.text('Coming since March'), findsOneWidget);
    expect(find.text('Nights with you'), findsOneWidget);
    expect(find.text('Notes and tags'), findsOneWidget);
    expect(find.text('Only your team sees these'), findsOneWidget);
    expect(find.text('Trivia regular'), findsOneWidget);
    expect(find.text('Add a tag'), findsOneWidget);

    await tester.tap(find.text('Filter'));
    expect(filters, 1);
    await tester.tap(find.text('Aanya Sharma'));
    await tester.tap(find.text('Add a tag'));
    await tester.enterText(find.byType(EditableText), 'Kabir');
    expect(calls.people.single.contactId, 'as');
    expect(calls.tag, 1);
    expect(calls.searches, ['Kabir']);
  });

  testWidgets('a person on a phone stacks who they are, Message, the stats, '
      'notes and tags and their nights', (tester) async {
    var message = 0;
    var tag = 0;
    await pumpPeopleBody(
      tester,
      CatchPageBody(
        child: HostPersonBody(
          state: personState(),
          onMessage: () => message++,
          onAddTag: () => tag++,
          onRetryHistory: () {},
          onRetry: () {},
          onRetryCalls: () {},
        ),
      ),
    );

    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('Coming since March'), findsOneWidget);
    expect(find.text('Nights'), findsOneWidget);
    expect(find.text('since March'), findsOneWidget);
    expect(find.text('Spent'), findsOneWidget);
    expect(find.text('₹3,494'), findsOneWidget);
    expect(find.text('Missed'), findsWidgets);
    expect(find.text('never a no-show'), findsOneWidget);
    expect(find.text('Booked'), findsOneWidget);
    expect(find.text('Came'), findsNWidgets(4));
    expect(find.textContaining('Loves the food round'), findsOneWidget);

    await tester.tap(find.text('Message'));
    await tester.tap(find.text('Add a tag'));
    expect(message, 1);
    expect(tag, 1);
  });

  testWidgets('a person with no nights says so', (tester) async {
    await pumpPeopleBody(
      tester,
      CatchPageBody(
        child: HostPersonBody(
          state: HostPersonState(
            status: HostPersonStatus.ready,
            detail: peopleDetail(events: const [], nights: 0, tags: const []),
          ),
          onMessage: () {},
          onAddTag: () {},
          onRetryHistory: () {},
          onRetry: () {},
          onRetryCalls: () {},
        ),
      ),
    );
    expect(find.text('No nights with you yet'), findsOneWidget);
    expect(find.text('never a no-show'), findsNothing);
  });
}
