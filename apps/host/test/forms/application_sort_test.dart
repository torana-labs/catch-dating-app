import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/sort/application_sort_body.dart';
import 'package:catch_host_app/forms/sort/application_sort_controller.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/forms/application_sort_fakes.dart';
import '../support/forms/forms_fixtures.dart';

const _tara = 'application-tara';
const _kabir = 'application-kabir';
const _request = HostFormResponseListRequest(
  organizerId: 'org',
  formId: 'join-the-run',
  includeApplications: true,
);

HostFormInboxEntry _person(
  String id, {
  HostApplicationPile? pile,
  HostApplicationReviewStatus review = HostApplicationReviewStatus.submitted,
  Duration age = const Duration(days: 2),
}) => formEntry(
  id: id,
  name: '${id[0].toUpperCase()}${id.substring(1)}',
  pile: pile,
  review: review,
  age: age,
);

void main() {
  group('controller', () {
    late SortFormsFake forms;
    late SortApplicationsFake applications;
    late ProviderContainer container;
    final provider = hostApplicationSortControllerProvider(_request);

    HostApplicationSortState state() => container.read(provider);
    List<String> inTab(HostPileFilter tab) => [
      for (final entry in state().inTab(tab)) entry.application!.applicationId,
    ];

    setUp(() async {
      forms = SortFormsFake();
      applications = SortApplicationsFake();
      container = ProviderContainer(
        overrides: [
          hostFormsRepositoryProvider.overrideWithValue(forms),
          hostApplicationRepositoryProvider.overrideWithValue(applications),
        ],
      );
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      forms
        ..show(HostApplicationReviewStatus.submitted, [_person('tara')])
        ..show(HostApplicationReviewStatus.inReview, [
          _person(
            'kabir',
            pile: HostApplicationPile.maybe,
            review: HostApplicationReviewStatus.inReview,
            age: const Duration(days: 1),
          ),
        ]);
      await flushTestEventQueue();
    });

    test('everyone nobody has answered is in one pile', () {
      expect(state().loading, isFalse);
      expect(state().entries.first.application!.applicationId, _kabir);
      expect(inTab(HostPileFilter.toSort), [_tara]);
      expect(inTab(HostPileFilter.maybe), [_kabir]);
      expect(state().count(HostPileFilter.letIn), 0);
    });

    test('a move shows at once and stays until the list has it', () async {
      final saving = container.read(provider.notifier).move({
        _tara: HostApplicationPile.letIn,
      });
      expect(inTab(HostPileFilter.letIn), [_tara]);
      applications.answer();
      expect(await saving, isEmpty);
      expect(applications.sent.single.toJson(), {
        'applicationId': _tara,
        'pile': 'letIn',
      });
      // The list has not caught up yet.
      expect(inTab(HostPileFilter.letIn), [_tara]);
      forms.show(HostApplicationReviewStatus.submitted, [
        _person('tara', pile: HostApplicationPile.letIn),
      ]);
      await flushTestEventQueue();
      expect(state().moves, isEmpty);
      // So a teammate's next move shows.
      forms.show(HostApplicationReviewStatus.submitted, [
        _person('tara', pile: HostApplicationPile.notNow),
      ]);
      await flushTestEventQueue();
      expect(inTab(HostPileFilter.notNow), [_tara]);
    });

    test('a move the server refuses or loses goes back', () async {
      final sorter = container.read(provider.notifier);
      final refused = sorter.move({
        _tara: HostApplicationPile.letIn,
        _kabir: HostApplicationPile.letIn,
      });
      applications.answer({_tara: HostApplicationSortOutcome.decided});
      expect(await refused, {_tara: HostApplicationSortOutcome.decided});
      expect(inTab(HostPileFilter.toSort), [_tara]);
      expect(inTab(HostPileFilter.letIn), [_kabir]);

      final lost = expectLater(
        sorter.move({_kabir: null}),
        throwsA(isA<StateError>()),
      );
      expect(inTab(HostPileFilter.toSort), [_kabir, _tara]);
      applications.fail();
      await lost;
      expect(inTab(HostPileFilter.letIn), [_kabir]);
    });

    test('someone answered elsewhere leaves the piles', () async {
      forms.show(HostApplicationReviewStatus.submitted, const []);
      await flushTestEventQueue();
      expect(state().entries.single.application!.applicationId, _kabir);
    });
  });

  group('body', () {
    late List<(String, HostApplicationPile?)> moved;
    late List<String> picks;
    Future<void> pump(
      WidgetTester tester,
      HostApplicationSortState state, {
      HostPileFilter tab = HostPileFilter.toSort,
      Set<String>? picked,
    }) => pumpFormsBody(
      tester,
      HostApplicationSortBody(
        state: state,
        tab: tab,
        now: formsNow,
        onTab: (_) {},
        onOpen: (_) {},
        onMove: (entry, pile) => moved.add((entry.entryId, pile)),
        onLoadMore: () {},
        onRetry: () {},
        picked: picked,
        onPick: picks.add,
        onPicking: () {},
        onPickAll: () {},
      ),
    );

    setUp(() {
      moved = [];
      picks = [];
    });

    testWidgets('a row says who, their answers, and takes one of three', (
      tester,
    ) async {
      await pump(tester, HostApplicationSortState(entries: [_person('tara')]));
      expect(
        find.textContaining('Steady pace · 5 km · Instagram'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('host-sort-$_tara-maybe')));
      expect(moved, [('entry-tara', HostApplicationPile.maybe)]);
      expect(
        find.text(
          'Your whole team sees these piles. '
          'Nobody here has been told anything yet.',
        ),
        findsOne,
      );
    });

    testWidgets('choosing the pile someone is in puts them back to sort', (
      tester,
    ) async {
      await pump(
        tester,
        HostApplicationSortState(
          entries: [_person('tara', pile: HostApplicationPile.maybe)],
        ),
        tab: HostPileFilter.maybe,
      );
      await tester.tap(find.byKey(const ValueKey('host-sort-$_tara-maybe')));
      expect(moved, [('entry-tara', null)]);
    });

    testWidgets('once someone is in, the bar says who has been told', (
      tester,
    ) async {
      await pump(
        tester,
        HostApplicationSortState(
          entries: [_person('tara', pile: HostApplicationPile.letIn)],
        ),
        tab: HostPileFilter.letIn,
      );
      expect(find.text('Your whole team sees these piles.'), findsOne);
    });

    testWidgets('picking several turns the rows into ticks', (tester) async {
      await pump(
        tester,
        HostApplicationSortState(entries: [_person('tara'), _person('kabir')]),
        picked: const {_tara},
      );
      expect(
        find.byKey(const ValueKey('host-sort-$_tara-maybe')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('host-sort-pick-$_kabir')));
      expect(picks, [_kabir]);
    });

    testWidgets('an empty pile, and nobody at all, say so', (tester) async {
      final sorted = HostApplicationSortState(
        entries: [_person('tara', pile: HostApplicationPile.maybe)],
      );
      await pump(tester, sorted);
      expect(find.text('Everyone is sorted'), findsOneWidget);
      await pump(tester, sorted, tab: HostPileFilter.notNow);
      expect(find.text('Nobody in Not now yet'), findsOneWidget);
      await pump(tester, const HostApplicationSortState());
      expect(find.text('Nobody is waiting'), findsOneWidget);
    });
  });
}
