import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/response_body.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

Future<void> _pumpResponses(
  WidgetTester tester,
  HostResponsesState state, {
  ValueChanged<HostResponsesFilter>? onFilter,
  ValueChanged<HostFormInboxEntry>? onOpen,
  VoidCallback? onRetry,
  VoidCallback? onShowAll,
  VoidCallback? onShare,
}) => pumpFormsBody(
  tester,
  HostResponsesBody(
    state: state,
    now: formsNow,
    onFilter: onFilter ?? (_) {},
    onOpen: onOpen ?? (_) {},
    onLoadMore: () {},
    onRetry: onRetry ?? () {},
    onShowAll: onShowAll ?? () {},
    onShare: onShare ?? () {},
  ),
);

void main() {
  group('Responses', () {
    testWidgets('an application form shows the review filter and one row '
        'per answer, with no switcher of its own', (tester) async {
      final filters = <HostResponsesFilter>[];
      final opened = <HostFormInboxEntry>[];
      await _pumpResponses(
        tester,
        HostResponsesState(
          status: HostResponsesStatus.content,
          filter: HostResponsesFilter.submitted,
          entries: formEntries,
        ),
        onFilter: filters.add,
        onOpen: opened.add,
      );

      // The switcher belongs to the screen's header.
      expect(find.text('Results'), findsNothing);
      expect(find.text('Questions'), findsNothing);
      expect(find.text('Reviewing'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('Tara Menon'), findsOneWidget);
      expect(find.text('Steady pace · 5 km · Instagram'), findsOneWidget);
      expect(find.text('New'), findsNWidgets(4));

      await tester.tap(find.text('In'));
      await tester.pump();
      expect(filters, [HostResponsesFilter.approved]);
      await tester.tap(find.text('Ishaan Bose'));
      expect(opened.single.entryId, 'entry-ishaan');
    });

    testWidgets('the filters carry Offered and each filter\'s count', (
      tester,
    ) async {
      final filters = <HostResponsesFilter>[];
      await _pumpResponses(
        tester,
        HostResponsesState(
          status: HostResponsesStatus.content,
          filter: HostResponsesFilter.submitted,
          counts: const {
            HostResponsesFilter.submitted: 4,
            HostResponsesFilter.offered: 2,
          },
          entries: formEntries,
        ),
        onFilter: filters.add,
      );

      expect(find.text('Offered'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      await tester.ensureVisible(find.text('Offered'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Offered'));
      await tester.pump();
      expect(filters, [HostResponsesFilter.offered]);
    });

    testWidgets('with no filter bar and no answers it says none came yet', (
      tester,
    ) async {
      await _pumpResponses(
        tester,
        const HostResponsesState(status: HostResponsesStatus.content),
      );

      expect(find.text('Reviewing'), findsNothing);
      expect(find.text('No responses yet'), findsOneWidget);
    });

    testWidgets('a form nobody answered offers Share, whatever the filter', (
      tester,
    ) async {
      var shared = 0;
      await _pumpResponses(
        tester,
        const HostResponsesState(
          status: HostResponsesStatus.content,
          filter: HostResponsesFilter.submitted,
          neverAnswered: true,
        ),
        onShare: () => shared++,
      );

      expect(find.text('No responses yet'), findsOneWidget);
      expect(find.text('No responses match'), findsNothing);
      await tester.tap(find.text('Share form'));
      expect(shared, 1);
    });

    testWidgets('a filter with no match says so and clears', (tester) async {
      var cleared = 0;
      await _pumpResponses(
        tester,
        const HostResponsesState(
          status: HostResponsesStatus.content,
          filter: HostResponsesFilter.declined,
        ),
        onShowAll: () => cleared++,
      );

      expect(find.text('No responses match'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      expect(cleared, 1);
    });

    testWidgets('a failed read keeps the filters above Try again', (
      tester,
    ) async {
      var retried = 0;
      final filters = <HostResponsesFilter>[];
      await _pumpResponses(
        tester,
        HostResponsesState(
          status: HostResponsesStatus.error,
          filter: HostResponsesFilter.submitted,
          error: StateError('offline'),
        ),
        onRetry: () => retried++,
        onFilter: filters.add,
      );

      expect(find.text('We couldn’t load responses'), findsOneWidget);
      expect(find.text('No responses yet'), findsNothing);
      expect(find.text('No responses match'), findsNothing);
      await tester.tap(find.text('In'));
      await tester.pump();
      expect(filters, [HostResponsesFilter.approved]);
      await tester.tap(find.text('Try again'));
      expect(retried, 1);
    });

    testWidgets('a later page that failed keeps the answers and offers Try '
        'again under them', (tester) async {
      await _pumpResponses(
        tester,
        HostResponsesState(
          status: HostResponsesStatus.content,
          entries: formEntries,
          canLoadMore: true,
          loadMoreError: StateError('offline'),
        ),
      );

      expect(find.text('Tara Menon'), findsOneWidget);
      expect(find.text('We couldn’t load more responses'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('Results say nothing is there only once they are read', (
      tester,
    ) async {
      var retried = 0;
      Future<void> pump(HostResponsesState state) => pumpFormsBody(
        tester,
        HostResponsesResultsBody(state: state, onRetry: () => retried++),
      );
      final nothing = find.text('Results show once people answer');

      await pump(
        const HostResponsesState(
          status: HostResponsesStatus.content,
          resultsPending: true,
        ),
      );
      expect(nothing, findsNothing);
      expect(find.byType(CatchSkeleton), findsWidgets);

      await pump(
        HostResponsesState(
          status: HostResponsesStatus.content,
          resultsError: StateError('offline'),
        ),
      );
      expect(nothing, findsNothing);
      expect(find.text('We couldn’t load the results'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(retried, 1);

      await pump(const HostResponsesState(status: HostResponsesStatus.content));
      expect(nothing, findsOneWidget);
    });

    testWidgets('Results counts each question', (tester) async {
      await pumpFormsBody(
        tester,
        HostResponsesResultsBody(
          state: HostResponsesState(
            status: HostResponsesStatus.content,
            results: formAnalytics.questions,
          ),
          onRetry: () {},
        ),
      );

      expect(find.text('Your easy pace'), findsOneWidget);
      expect(find.text('61 answers'), findsOneWidget);
      expect(find.text('Steady'), findsOneWidget);
      expect(find.text('32'), findsOneWidget);
    });
  });

  group('One answer', () {
    testWidgets('shows the person, their answers, the payment and the note', (
      tester,
    ) async {
      final note = TextEditingController(text: 'Knee injury, 5 km loop');
      addTearDown(note.dispose);
      await pumpFormsBody(
        tester,
        HostResponseBody(
          state: const HostResponseState(
            status: HostResponseStatus.content,
            name: 'Tara Menon',
            review: HostApplicationReviewStatus.submitted,
            facts: ['Instagram bio', '+919000000015'],
            answers: [
              HostResponseAnswer(
                question: 'Your easy pace',
                answer: 'Steady, 6:00 to 7:00 a km',
              ),
              HostResponseAnswer(
                question: 'Anything we should know?',
                answer: null,
              ),
            ],
            payment: '₹499.00 · Captured',
            showNote: true,
          ),
          note: note,
          onOpenFile: (_) {},
        ),
      );

      expect(find.text('Tara Menon'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Instagram bio · +919000000015'), findsOneWidget);
      expect(find.text('Answers'), findsOneWidget);
      expect(find.text('Steady, 6:00 to 7:00 a km'), findsOneWidget);
      expect(find.text('Left blank'), findsOneWidget);
      expect(find.text('₹499.00 · Captured'), findsOneWidget);
      expect(find.text('Your note'), findsOneWidget);
      expect(find.text('Knee injury, 5 km loop'), findsOneWidget);
    });

    testWidgets('somebody who left everything blank gets one line, not one '
        'per question', (tester) async {
      final note = TextEditingController();
      addTearDown(note.dispose);
      await pumpFormsBody(
        tester,
        HostResponseBody(
          state: const HostResponseState(
            status: HostResponseStatus.content,
            name: 'Tara Menon',
            answers: [
              HostResponseAnswer(question: 'Your easy pace', answer: null),
              HostResponseAnswer(question: 'Anything else?', answer: null),
            ],
          ),
          note: note,
          onOpenFile: (_) {},
        ),
      );

      expect(find.text('They left every question blank'), findsOneWidget);
      expect(find.text('Left blank'), findsNothing);
    });

    testWidgets('an answer nobody reviews has no note', (tester) async {
      final note = TextEditingController();
      addTearDown(note.dispose);
      await pumpFormsBody(
        tester,
        HostResponseBody(
          state: const HostResponseState(
            status: HostResponseStatus.content,
            withdrawn: true,
          ),
          note: note,
          onOpenFile: (_) {},
        ),
      );

      expect(find.text('Someone'), findsOneWidget);
      expect(find.text('Withdrawn'), findsOneWidget);
      expect(find.text('They left every question blank'), findsOneWidget);
      expect(find.text('Your note'), findsNothing);
    });
  });
}
