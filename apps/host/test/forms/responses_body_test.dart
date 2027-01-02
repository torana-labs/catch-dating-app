import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/response_body.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

Future<void> _pumpResponses(
  WidgetTester tester,
  HostResponsesState state, {
  ValueChanged<String>? onSearch,
  VoidCallback? onFilters,
  ValueChanged<HostFormInboxEntry>? onOpen,
}) => pumpFormsBody(
  tester,
  HostResponsesBody(
    state: state,
    now: formsNow,
    onSearch: onSearch ?? (_) {},
    onFilters: onFilters,
    onOpen: onOpen ?? (_) {},
    onLoadMore: () {},
  ),
);

void main() {
  group('Answers', () {
    testWidgets('an application form shows a search and one row per answer, '
        'with no switcher of its own', (tester) async {
      final searches = <String>[];
      final opened = <HostFormInboxEntry>[];
      var filters = 0;
      await _pumpResponses(
        tester,
        HostResponsesState(
          status: HostResponsesStatus.content,
          filter: HostResponsesFilter.inReview,
          entries: formEntries,
        ),
        onSearch: searches.add,
        onFilters: () => filters++,
        onOpen: opened.add,
      );

      // The switcher belongs to the screen's header, the statuses to the
      // filters, and the heading says which answers these are.
      expect(find.text('Results'), findsNothing);
      expect(find.text('Questions'), findsNothing);
      expect(find.text('Not now'), findsNothing);
      expect(find.text('Reviewing'), findsOneWidget);
      expect(find.text('Tara Menon'), findsOneWidget);
      expect(
        find.textContaining('Steady pace · 5 km · Instagram'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('host-responses-search')),
        'Tara',
      );
      expect(searches, ['Tara']);
      await tester.tap(find.text('Filter'));
      expect(filters, 1);
      await tester.tap(find.text('Ishaan Bose'));
      expect(opened.single.entryId, 'entry-ishaan');
    });

    testWidgets('with no answers it says none came yet', (tester) async {
      await _pumpResponses(
        tester,
        const HostResponsesState(status: HostResponsesStatus.content),
      );

      expect(find.text('No answers yet'), findsOneWidget);
    });

    testWidgets('counts that are not there yet can be asked for again', (
      tester,
    ) async {
      var asked = 0;
      await pumpFormsBody(
        tester,
        HostResponsesResultsBody(
          onRetry: () => asked++,
          state: const HostResponsesState(
            status: HostResponsesStatus.content,
            resultsError: DocumentNotFoundException('form analytics'),
          ),
        ),
      );
      expect(find.text('This form isn’t here anymore'), findsNothing);
      await tester.tap(find.byType(CatchButton));
      expect(asked, 1);
    });

    testWidgets('Results counts each question', (tester) async {
      await pumpFormsBody(
        tester,
        HostResponsesResultsBody(
          onRetry: () {},
          state: HostResponsesState(
            status: HostResponsesStatus.content,
            results: formAnalytics.questions,
          ),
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
      await pumpFormsBody(
        tester,
        HostResponseBody(
          data: const CatchData.ready(
            HostResponseState(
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
          ),
          note: 'Knee injury, 5 km loop',
          onNote: (_) {},
          onOpenFile: (_) {},
        ),
      );

      expect(find.text('Tara Menon'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      expect(find.textContaining('+91 90000 00015'), findsOneWidget);
      expect(find.text('Steady, 6:00 to 7:00 a km'), findsOneWidget);
      expect(find.text('Left blank'), findsOneWidget);
      expect(find.text('₹499.00 · Captured'), findsOneWidget);
      expect(find.text('Note only your team sees'), findsOneWidget);
      expect(find.text('Knee injury, 5 km loop'), findsOneWidget);
    });

    testWidgets('an answer nobody reviews has no note', (tester) async {
      await pumpFormsBody(
        tester,
        HostResponseBody(
          data: const CatchData.ready(HostResponseState(withdrawn: true)),
          note: '',
          onNote: (_) {},
          onOpenFile: (_) {},
        ),
      );

      expect(find.text('Someone'), findsOneWidget);
      expect(find.text('Withdrawn'), findsOneWidget);
      expect(find.text('No answers to show.'), findsOneWidget);
      expect(find.text('Note only your team sees'), findsNothing);
    });
  });
}
