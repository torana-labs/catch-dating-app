import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_body.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/duplicates/widgets/merge_confirm_sheet.dart';
import 'package:catch_host_app/people/parts/people_duplicates_row.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../people_test_pump.dart';
import 'duplicates_fixtures.dart';

class _Calls {
  final views = <HostDuplicatesFilter>[];
  final merges = <String>[];
  final different = <String>[];
  final reopened = <String>[];
  int more = 0;
  int retry = 0;
}

Future<_Calls> _pump(
  WidgetTester tester,
  HostDuplicatesState state, {
  Map<String, HostDuplicateAttempt> attempts = const {},
  Object? undoError,
}) async {
  final calls = _Calls();
  await pumpPeopleBody(
    tester,
    HostPeopleDuplicatesBody(
      state: state,
      attempts: attempts,
      undoError: undoError,
      onView: calls.views.add,
      onDecide: (pair, decision) => switch (decision) {
        HostDuplicateDecision.merge => calls.merges,
        HostDuplicateDecision.different => calls.different,
        HostDuplicateDecision.reopen => calls.reopened,
      }.add(pair.candidateId),
      onLoadMore: () => calls.more++,
      onRetry: () => calls.retry++,
    ),
  );
  return calls;
}

HostDuplicatesState _ready({
  HostDuplicatesFilter view = HostDuplicatesFilter.open,
  List<HostContactMergeCandidate>? pairs,
  bool canLoadMore = false,
  Object? loadMoreError,
  bool truncated = false,
}) => HostDuplicatesState(
  status: HostDuplicatesStatus.ready,
  view: view,
  pairs: pairs ?? [duplicatePair('pair-1')],
  openCount: 1,
  markedCount: 2,
  canLoadMore: canLoadMore,
  loadMoreError: loadMoreError,
  truncated: truncated,
);

void main() {
  testWidgets('a pair shows both people side by side with the evidence, '
      'shared events and sources, and runs Merge and Not the same '
      'person', (tester) async {
    final calls = await _pump(tester, _ready(truncated: true));

    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('Rhea K'), findsOneWidget);
    expect(find.textContaining('+91 98000 00001'), findsNWidgets(2));
    expect(find.textContaining('rhea@example.com'), findsOneWidget);
    expect(
      find.textContaining('From an ${Brand.name} booking'),
      findsOneWidget,
    );
    expect(find.textContaining('From a spreadsheet'), findsOneWidget);
    expect(find.textContaining('· ${Brand.name} account'), findsOneWidget);
    expect(find.text('Same confirmed phone'), findsOneWidget);
    expect(find.text('Both at 2 events'), findsOneWidget);
    expect(find.textContaining('The same name alone doesn’t count'), findsOne);
    expect(find.textContaining('more may show up later'), findsOne);

    await tester.tap(find.byKey(const ValueKey('host-duplicate-merge-pair-1')));
    await tester.tap(
      find.byKey(const ValueKey('host-duplicate-different-pair-1')),
    );
    await tester.tap(find.text('Marked different'));

    expect(calls.merges, ['pair-1']);
    expect(calls.different, ['pair-1']);
    expect(calls.views, [HostDuplicatesFilter.markedDifferent]);
    expect(find.text('Show again'), findsNothing);
  });

  testWidgets('while one pair is decided, another can be', (tester) async {
    final calls = await _pump(
      tester,
      _ready(pairs: [duplicatePair('pair-1'), duplicatePair('pair-2')]),
      attempts: {
        'pair-1': (decision: HostDuplicateDecision.different, error: null),
      },
    );

    await tester.tap(find.byKey(const ValueKey('host-duplicate-merge-pair-2')));
    await tester.tap(
      find.byKey(const ValueKey('host-duplicate-different-pair-2')),
    );

    expect(calls.merges, ['pair-2']);
    expect(calls.different, ['pair-2']);
    // Only the pressed button says it is at work.
    expect(
      tester
          .widgetList<CatchButton>(find.byType(CatchButton))
          .where((button) => button.status == CatchButtonStatus.loading)
          .single
          .key,
      const ValueKey('host-duplicate-different-pair-1'),
    );
  });

  testWidgets('a decision that failed says so at its pair, and can be tried '
      'again', (tester) async {
    final calls = await _pump(
      tester,
      _ready(pairs: [duplicatePair('pair-1'), duplicatePair('pair-2')]),
      attempts: {
        'pair-2': (
          decision: HostDuplicateDecision.merge,
          error: StateError('offline'),
        ),
      },
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('host-duplicate-pair-pair-2')),
        matching: find.byType(CatchNotice),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('host-duplicate-merge-pair-2')));
    expect(calls.merges, ['pair-2']);
  });

  testWidgets('an undo that failed is said even when no pair is left, and a '
      'failed decision when its pair is in the other view', (tester) async {
    await _pump(
      tester,
      const HostDuplicatesState(status: HostDuplicatesStatus.ready),
      undoError: StateError('offline'),
    );
    expect(find.byType(CatchNotice), findsOneWidget);

    await _pump(
      tester,
      _ready(view: HostDuplicatesFilter.markedDifferent),
      attempts: {
        'elsewhere': (
          decision: HostDuplicateDecision.merge,
          error: StateError('offline'),
        ),
      },
    );
    expect(find.byType(CatchNotice), findsOneWidget);
  });

  testWidgets('Marked different offers Show again, only to the teammate who '
      'marked the pair', (tester) async {
    final calls = await _pump(
      tester,
      _ready(
        view: HostDuplicatesFilter.markedDifferent,
        pairs: [
          duplicatePair('pair-1', marked: true),
          duplicatePair('pair-2', marked: true, canReopen: false),
        ],
      ),
    );

    expect(find.text('Merge'), findsNothing);
    expect(
      find.text('Only the teammate who marked this can show it again.'),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('host-duplicate-reopen-pair-1')),
    );
    expect(
      find.byKey(const ValueKey('host-duplicate-reopen-pair-2')),
      findsNothing,
    );

    expect(calls.reopened, ['pair-1']);
  });

  testWidgets('the review shows its empty, error and Show more states', (
    tester,
  ) async {
    var calls = await _pump(tester, _ready(pairs: const []));
    expect(find.text('No possible duplicates.'), findsOneWidget);

    calls = await _pump(
      tester,
      const HostDuplicatesState(status: HostDuplicatesStatus.error),
    );
    expect(find.text('We couldn’t load possible duplicates'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);

    calls = await _pump(tester, _ready(canLoadMore: true));
    expect(find.text('Show more'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-duplicates-show-more')));
    expect(calls.more, 1);

    calls = await _pump(
      tester,
      _ready(canLoadMore: true, loadMoreError: StateError('offline')),
    );
    expect(find.text('We couldn’t load more pairs.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(calls.more, 1);
  });

  testWidgets('the People row counts the pairs to review', (tester) async {
    var taps = 0;
    await pumpPeopleBody(
      tester,
      PeopleDuplicatesRow(
        summary: const HostPeopleDuplicateSummary(
          openCount: 3,
          markedCount: 0,
          atLeast: false,
        ),
        onTap: () => taps++,
      ),
    );

    expect(find.text('Possible duplicates'), findsOneWidget);
    expect(find.text('3 pairs to review'), findsOneWidget);
    await tester.tap(find.text('Possible duplicates'));
    expect(taps, 1);
  });

  group('merge confirmation', () {
    Future<List<String?>> pumpSheet(
      WidgetTester tester,
      HostContactMergeCandidate pair,
    ) async {
      final popped = <String?>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchRoot(
            child: Builder(
              builder: (context) => CatchButton(
                label: 'Open',
                onPressed: () async => popped.add(
                  await showCatchBottomSheet<String>(
                    context: context,
                    builder: (_) => HostMergeConfirmSheet(pair: pair),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await pumpFeatureUi(tester);
      return popped;
    }

    testWidgets('keeps the Catch account by default, says what moves and '
        'that it can be undone, and pops the kept record', (tester) async {
      final popped = await pumpSheet(tester, duplicatePair('pair-1'));

      expect(find.text('Are these the same person?'), findsOneWidget);
      // What tells the two apart is there before one of them goes.
      expect(find.textContaining('rhea@example.com'), findsOneWidget);
      expect(find.textContaining('From a spreadsheet'), findsOneWidget);
      expect(
        find.text(
          'Rhea K’s events, sources and contact details move to Rhea '
          'Kapoor, and Rhea K leaves your People list. Notes, tags and calls '
          'saved for Rhea K don’t move.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('You can undo this from Rhea Kapoor’s page.'),
        findsOneWidget,
      );
      expect(find.textContaining('differ'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('host-merge-keep-rk-import')));
      await tester.pump();
      expect(
        find.text('You can undo this from Rhea K’s page.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('host-merge-confirm')));
      await pumpFeatureUi(tester);

      expect(popped, ['rk-import']);
    });

    testWidgets('names the phone and email differences it confirms', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        duplicatePair(
          'pair-1',
          matchKinds: const ['sameImportedPhone'],
          contacts: [
            duplicatePersonMap(
              'a',
              'Ishaan Mehta',
              phone: '+919800000002',
              email: 'ishaan@example.com',
            ),
            duplicatePersonMap(
              'b',
              'Ishaan M',
              phone: '+919800000003',
              email: 'im@example.com',
            ),
          ],
        ),
      );

      expect(
        find.text(
          'Their phone numbers differ. Merge only if they are the same person.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Their emails differ. Merge only if they are the same person.',
        ),
        findsOneWidget,
      );
    });
  });
}
