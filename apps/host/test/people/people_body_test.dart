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

  testWidgets('a next page that failed says so above Show more', (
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
    expect(find.textContaining('couldn’t load more'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    await tester.ensureVisible(find.text('Show more'));
    await tester.tap(find.text('Show more'));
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
    final calls = await _pumpPhone(
      tester,
      peopleState(status: HostPeopleStatus.error),
    );
    expect(find.text('We couldn’t load your people'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);

    await _pumpPhone(tester, peopleState(status: HostPeopleStatus.loading));
    expect(find.byType(CatchSkeleton), findsOneWidget);

    await _pumpPhone(
      tester,
      const HostPeopleState(status: HostPeopleStatus.ready),
    );
    expect(find.text('Nobody here yet'), findsOneWidget);
    expect(find.byType(CatchSearchField), findsNothing);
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
        ),
      ),
    );
    expect(find.text('No nights with you yet'), findsOneWidget);
    expect(find.text('No nights yet.'), findsOneWidget);
    expect(find.text('never a no-show'), findsNothing);
  });
}
