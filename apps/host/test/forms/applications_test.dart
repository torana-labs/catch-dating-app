import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/applications_body.dart';
import 'package:catch_host_app/forms/applications_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

void main() {
  final first = formEntry(
    id: 'tara',
    name: 'Tara Menon',
    age: const Duration(days: 3),
  );
  final second = formEntry(
    id: 'nikhil',
    name: 'Nikhil Rao',
    review: HostApplicationReviewStatus.inReview,
    age: const Duration(hours: 3),
  );

  test('the longest wait comes first, and the count waits for every page', () {
    final state = HostApplicationsState.of([second, first]);
    expect(state.groups.single.formTitle, 'Join the Sunday run');
    expect(state.groups.single.entries, [first, second]);
    expect(state.total, 2);
    expect(HostApplicationsState.of([first], canLoadMore: true).total, isNull);
  });

  testWidgets('people wait under the form they answered, in one box', (
    tester,
  ) async {
    final opened = <HostFormInboxEntry>[];
    await pumpFormsBody(
      tester,
      HostApplicationsBody(
        state: HostApplicationsState.of([second, first]),
        now: formsNow,
        onOpen: opened.add,
        onLoadMore: () {},
      ),
    );
    expect(find.text('Join the Sunday run'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Tara Menon')).dy,
      lessThan(tester.getTopLeft(find.text('Nikhil Rao')).dy),
    );
    // Only the one already being looked at wears a badge.
    expect(find.byType(CatchBadge), findsOneWidget);
    await tester.tap(find.text('Nikhil Rao'));
    expect(opened, [second]);
  });

  testWidgets('nobody waiting says so', (tester) async {
    await pumpFormsBody(
      tester,
      HostApplicationsBody(
        state: HostApplicationsState.of(const []),
        now: formsNow,
        onOpen: (_) {},
        onLoadMore: () {},
      ),
    );
    expect(find.text('Nobody is waiting'), findsOneWidget);
    expect(find.byType(CatchEmptyState), findsOneWidget);
    expect(find.byType(CatchIndexRow), findsNothing);
  });

  testWidgets('a later page that failed keeps the people read and asks again', (
    tester,
  ) async {
    var more = 0;
    await pumpFormsBody(
      tester,
      HostApplicationsBody(
        state: HostApplicationsState.of(
          [first],
          canLoadMore: true,
          loadMoreFailed: true,
        ),
        now: formsNow,
        onOpen: (_) {},
        onLoadMore: () => more++,
      ),
    );
    expect(find.text('Tara Menon'), findsOneWidget);
    expect(find.text('Nobody is waiting'), findsNothing);
    expect(find.text('We couldn’t load more applications'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(more, 1);
  });
}
