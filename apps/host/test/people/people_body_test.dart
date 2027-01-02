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
    expect(find.text('Search people'), findsOneWidget);
    expect(find.text('1,284 people, most recent first'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('6 events · last on Tue 20 Oct'), findsOneWidget);
    expect(find.text('No events yet'), findsNWidgets(2));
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

  testWidgets('a next page that failed says so above Try again', (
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
        list: HostPeopleBody(
          state: peopleState(),
          selectedContactId: 'rk',
          onSearch: calls.searches.add,
          onFilters: () => filters++,
          onOpenPerson: calls.people.add,
          onLoadMore: () => calls.more++,
          onRetry: () => calls.retry++,
        ),
        person: HostPersonBody(
          now: DateTime(2026, 10, 27),
          state: personState(),
          pane: true,
          onMessage: () => calls.message++,
          onEditTags: () => calls.tag++,
          onRetry: () => calls.retry++,
          onRetryHistory: () {},
        ),
      ),
      size: peopleDesktop,
    );

    // The list pane has no header of its own: the screen's carries People.
    expect(find.byType(CatchPaneHeader), findsOneWidget);
    expect(find.text('1,284 people, most recent first'), findsOneWidget);
    expect(find.text('Search people'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsWidgets);
    expect(find.text('Coming since March'), findsOneWidget);
    expect(find.text('Events with you'), findsOneWidget);
    expect(find.text('Notes and tags'), findsOneWidget);
    expect(find.text('Only your team sees these'), findsOneWidget);
    expect(find.textContaining('Trivia regular'), findsOneWidget);
    // The tags' row does both, so nothing else offers a tag.
    expect(find.text('Add a tag'), findsNothing);

    await tester.tap(find.text('Filter'));
    expect(filters, 1);
    await tester.tap(find.text('Aanya Sharma'));
    await tester.ensureVisible(find.text('Edit tags'));
    await tester.pump();
    await tester.tap(find.text('Edit tags'));
    await tester.enterText(find.byType(EditableText), 'Kabir');
    expect(calls.people.single.contactId, 'as');
    expect(calls.tag, 1);
    expect(calls.searches, ['Kabir']);
  });

  testWidgets('a list with nobody in it does not ask to pick someone', (
    tester,
  ) async {
    for (final (state, asks) in [
      (peopleState(), findsOneWidget),
      (const HostPeopleState(status: HostPeopleStatus.ready), findsNothing),
      (const HostPeopleState(status: HostPeopleStatus.loading), findsNothing),
    ]) {
      await pumpPeopleBody(
        tester,
        HostPeopleDesktopBody(
          list: HostPeopleBody(
            state: state,
            onSearch: (_) {},
            onFilters: () {},
            onOpenPerson: (_) {},
            onLoadMore: () {},
            onRetry: () {},
          ),
          person: null,
        ),
        size: peopleDesktop,
      );
      expect(find.text('Pick someone to see them here.'), asks);
    }
  });

  testWidgets('a person on a phone stacks who they are, Message, the stats, '
      'notes and tags and their events', (tester) async {
    var message = 0;
    var tag = 0;
    await pumpPeopleBody(
      tester,
      HostPersonBody(
        now: DateTime(2026, 10, 27),
        state: personState(),
        onMessage: () => message++,
        onEditTags: () => tag++,
        onRetryHistory: () {},
        onRetry: () {},
      ),
    );

    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('Coming since March'), findsOneWidget);
    expect(find.text('Events'), findsOneWidget);
    expect(find.text('since March'), findsOneWidget);
    expect(find.text('Spent'), findsOneWidget);
    expect(find.text('₹3,494'), findsOneWidget);
    expect(find.text('Missed'), findsWidgets);
    expect(find.textContaining('Booked'), findsOneWidget);
    expect(find.textContaining(RegExp('^Came')), findsNWidgets(4));
    expect(find.textContaining('Loves the food round'), findsOneWidget);

    await tester.tap(find.text('Message'));
    await tester.tap(find.text('Edit tags'));
    expect(message, 1);
    expect(tag, 1);
  });

  testWidgets('a person with no nights says so', (tester) async {
    var tag = 0;
    await pumpPeopleBody(
      tester,
      HostPersonBody(
        now: DateTime(2026, 10, 27),
        state: HostPersonState(
          status: HostPersonStatus.ready,
          detail: peopleDetail(events: const [], nights: 0, tags: const []),
        ),
        onMessage: () {},
        onEditTags: () => tag++,
        onRetryHistory: () {},
        onRetry: () {},
      ),
    );
    expect(find.text('No events with you yet'), findsOneWidget);
    expect(find.text('No events yet.'), findsOneWidget);
    // Without a tag there is no row to edit them in.
    await tester.tap(find.text('Add a tag'));
    expect(tag, 1);
    expect(find.text('never a no-show'), findsNothing);
  });
}
