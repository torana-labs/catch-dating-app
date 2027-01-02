import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/response_screen.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_screen.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/forms/application_sort_fakes.dart';
import '../support/forms/forms_fixtures.dart';

const _organizer = 'lantern-lane';
const _form = 'join-the-run';

/// Sorting on the real pages: an application form opens on Sort, people
/// leave To sort as they are moved, and one person's page sorts them and
/// opens the next.
void main() {
  late SortApplicationsFake applications;
  late SortFormsFake forms;

  Future<void> open(
    WidgetTester tester, {
    HostFormPurpose purpose = HostFormPurpose.application,
    HostApplicationBalanceRead? balance = const HostApplicationBalanceRead(),
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    forms = SortFormsFake()
      ..show(HostApplicationReviewStatus.submitted, formEntries)
      ..show(HostApplicationReviewStatus.inReview, const []);
    applications = SortApplicationsFake()..balance = balance;
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const HostResponsesScreen(organizerId: _organizer, formId: _form),
        ),
        GoRoute(
          path: '/applications/:applicationId',
          name: Routes.hostApplicationDetailScreen.name,
          builder: (_, state) => HostResponseScreen.application(
            key: state.pageKey,
            organizerId: _organizer,
            applicationId: state.pathParameters['applicationId']!,
            queue: state.extra as HostResponsesQueue?,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          hostFormsRepositoryProvider.overrideWithValue(forms),
          hostApplicationRepositoryProvider.overrideWithValue(applications),
          hostFormEditorControllerProvider(
            _organizer,
            _form,
          ).overrideWith(() => SortFormEditorFake(purpose)),
          for (final id in ['tara', 'ishaan', 'nikhil'])
            hostApplicationDetailProvider(
              _organizer,
              'application-$id',
            ).overrideWith((_) => Stream.value(_detail(id))),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(ValueKey<String>(key));
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await pumpFeatureUi(tester);
  }

  CatchNoticeData? notice(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(HostResponsesScreen, skipOffstage: false)),
  ).read(catchNoticeControllerProvider).current;

  testWidgets('an application form opens on Sort, and moves can be undone', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(HostApplicationSortBody), findsOneWidget);
    await tap(tester, 'host-sort-application-tara-letIn');
    expect(find.text('Tara Menon'), findsNothing);
    expect(notice(tester)!.title, 'Tara Menon moved to In');
    applications.answer();
    await pumpFeatureUi(tester);
    expect(notice(tester)!.actionLabel, 'Undo');
    notice(tester)!.onAction!();
    await pumpFeatureUi(tester);
    expect(find.text('Tara Menon'), findsOneWidget);
    expect(applications.sent.single.pile, isNull);
    applications.answer();
    await pumpFeatureUi(tester);
  });

  testWidgets('a move that failed says so over its row until the next one', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'host-sort-application-tara-letIn');
    applications.fail();
    await pumpFeatureUi(tester);
    final failure = find.byKey(const ValueKey('host-sort-failed'));
    expect(failure, findsOneWidget);
    expect(
      tester.getTopLeft(failure).dy,
      lessThan(tester.getTopLeft(find.text('Tara Menon')).dy),
    );
    expect(
      tester.getTopLeft(failure).dy,
      greaterThan(tester.getTopLeft(find.text('Ishaan Bose')).dy),
    );
    // Nothing moved, so nothing offers to undo it.
    expect(notice(tester), isNull);
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(failure, findsOneWidget);

    await tap(tester, 'host-sort-application-ishaan-maybe');
    expect(failure, findsNothing);
    applications.answer();
    await pumpFeatureUi(tester);
  });

  testWidgets('a name is asked for once the typing rests', (tester) async {
    await open(tester, purpose: HostFormPurpose.survey);
    forms.queries.clear();
    final search = find.byKey(const ValueKey<String>('host-responses-search'));
    await tester.enterText(search, 'Ta');
    await tester.enterText(search, 'Tara ');
    await tester.pump();
    expect(forms.queries, isEmpty);
    await pumpFeatureUiFor(tester, CatchMotion.searchDebounce);
    await pumpFeatureUi(tester);
    expect(forms.queries, ['Tara']);
    expect(find.text('Tara Menon'), findsOneWidget);
    expect(find.text('Ishaan Bose'), findsNothing);

    forms.queries.clear();
    await tester.enterText(search, '');
    await pumpFeatureUi(tester);
    expect(forms.queries, everyElement(isNull));
    expect(find.text('Ishaan Bose'), findsOneWidget);
  });

  testWidgets('several people move together', (tester) async {
    await open(tester);
    await tap(tester, 'host-sort-pick');
    expect(find.text('Pick people to move together'), findsOneWidget);
    await tap(tester, 'host-sort-pick-all');
    await tap(tester, 'host-sort-pick-application-nikhil');
    expect(find.text('Move these 2 to'), findsOneWidget);
    await tap(tester, 'host-sort-dock-notNow');
    expect(
      {for (final move in applications.sent) move.applicationId},
      {'application-tara', 'application-ishaan'},
    );
    expect(find.text('Nikhil Rao'), findsOneWidget);
    expect(find.text('Tara Menon'), findsNothing);
    // One left, so there is nothing to pick together.
    expect(find.byKey(const ValueKey('host-sort-pick')), findsNothing);
    applications.answer();
    await pumpFeatureUi(tester);
  });

  testWidgets('one person’s page keeps the note and opens the next', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Ishaan Bose'));
    await pumpFeatureUi(tester);
    expect(find.text('3 left to sort'), findsOneWidget);
    // Nothing here answers them.
    expect(find.text('Offer a place'), findsNothing);
    final input = find.descendant(
      of: find.byKey(const ValueKey('host-response-note')),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(input);
    await tester.enterText(input, 'Came with Nikhil');
    await pumpFeatureUi(tester);
    await tap(tester, 'host-sort-dock-maybe');
    final sent = applications.sent.single;
    expect(sent.applicationId, 'application-ishaan');
    expect(sent.pile, HostApplicationPile.maybe);
    expect(sent.note, (text: 'Came with Nikhil', expectedRevision: 2));
    applications.answer();
    await pumpFeatureUi(tester);
    // Newest first, so Tara is the one after Ishaan.
    expect(find.text('2 left to sort'), findsOneWidget);
    expect(find.text('Tara Menon'), findsWidgets);
    await tap(tester, 'host-sort-dock-notNow');
    applications.answer();
    await pumpFeatureUi(tester);
    await tap(tester, 'host-sort-dock-letIn');
    applications.answer();
    await pumpFeatureUi(tester);
    // Nobody is left, so it is back on the piles.
    expect(find.byType(HostResponseScreen), findsNothing);
    expect(find.text('Everyone is sorted'), findsOneWidget);
  });

  testWidgets('a note a teammate changed stays on the page', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text('Tara Menon'));
    await tester.pump();
    await tester.tap(find.text('Tara Menon'));
    await pumpFeatureUi(tester);
    final input = find.descendant(
      of: find.byKey(const ValueKey('host-response-note')),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(input);
    await tester.enterText(input, 'Mine');
    await pumpFeatureUi(tester);
    await tap(tester, 'host-sort-dock-letIn');
    applications.answer({
      'application-tara': HostApplicationSortOutcome.changed,
    });
    await pumpFeatureUi(tester);
    expect(notice(tester), isNull);
    expect(find.textContaining('changed this note'), findsOneWidget);
    expect(find.text('3 left to sort'), findsOneWidget);
    expect(tester.widget<EditableText>(input).controller.text, 'Mine');
  });

  testWidgets('the count follows every move, and the answer it goes by', (
    tester,
  ) async {
    await open(
      tester,
      balance: const HostApplicationBalanceRead(
        questions: [
          (
            questionId: 'side',
            label: 'Which side will you join?',
            options: {'women': 'Women', 'men': 'Men'},
          ),
        ],
        people: {
          'application-tara': (alreadyIn: false, pile: null, answer: 'women'),
          'application-nikhil': (alreadyIn: false, pile: null, answer: 'men'),
          'application-old': (alreadyIn: true, pile: null, answer: 'women'),
        },
        event: (capacity: 24, booked: 0),
      ),
    );
    expect(find.text('1 of 24 places'), findsOneWidget);
    expect(find.text('Women'), findsNothing);
    await tester.tap(find.text('Count by an answer'));
    await pumpFeatureUi(tester);
    await tap(tester, 'host-balance-question');
    await tester.tap(find.text('Which side will you join?'));
    await pumpFeatureUi(tester);
    await tester.tap(find.bySemanticsLabel('More Women'));
    await pumpFeatureUi(tester);
    await tester.tap(find.bySemanticsLabel('More Women'));
    await pumpFeatureUi(tester);
    // A save that fails keeps the sheet, with what was chosen.
    final read = applications.balance;
    applications.balance = null;
    await tap(tester, 'host-balance-save');
    expect(find.bySemanticsLabel('More Women'), findsOneWidget);
    applications.balance = read;
    await tap(tester, 'host-balance-save');
    expect(applications.balance!.balance!.goals, {'women': 2});
    expect(find.text('Women · 1 of 2'), findsOneWidget);
    await tap(tester, 'host-sort-application-tara-letIn');
    // Before the server has it.
    expect(find.text('2 of 24 places'), findsOneWidget);
    expect(find.text('Women · 2 of 2'), findsOneWidget);
    applications.answer();
    await pumpFeatureUi(tester);
  });

  testWidgets('someone new is counted, and a failed count can be read again', (
    tester,
  ) async {
    await open(tester, balance: null);
    expect(find.text('The count could not load.'), findsOneWidget);
    // Sorting goes on without it.
    expect(find.text('Tara Menon'), findsOneWidget);
    applications.balance = const HostApplicationBalanceRead();
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Nobody in yet'), findsOneWidget);
    final reads = applications.balanceReads;
    forms.show(HostApplicationReviewStatus.submitted, [
      ...formEntries,
      formEntry(id: 'meera', name: 'Meera Joshi'),
    ]);
    await pumpFeatureUi(tester);
    expect(applications.balanceReads, reads + 1);
  });

  testWidgets('Review and send answers the piles, and says who is left', (
    tester,
  ) async {
    await open(tester);
    expect(find.byKey(const ValueKey('host-sort-review')), findsNothing);
    await tap(tester, 'host-sort-application-tara-letIn');
    applications.answer();
    await tap(tester, 'host-sort-application-nikhil-notNow');
    applications.answer();
    await pumpFeatureUi(tester);
    expect(
      find.text('1 in, 1 not now. Nobody has been told yet.'),
      findsOneWidget,
    );
    await tap(tester, 'host-sort-review');
    expect(find.text('Let 1 person in'), findsOneWidget);
    expect(find.text('Tell 1 person not now'), findsOneWidget);
    expect(find.text('1 to sort'), findsOneWidget);
    expect(find.text('Send 2 answers'), findsOneWidget);
    // Only the ones who are in, this time.
    await tap(tester, 'host-answer-notNow');
    expect(find.text('Send 1 answer'), findsOneWidget);
    applications.answerOutcomes = const {
      'application-tara': HostApplicationAnswerOutcome.noContact,
    };
    await tap(tester, 'host-answer-send');
    expect(applications.answered, [
      {'application-tara': HostApplicationPile.letIn},
    ]);
    expect(find.text('1 person was left out'), findsOneWidget);
    expect(
      find.text('They left no phone or email. Add one, then let them in.'),
      findsOneWidget,
    );
    // Sending the same again would not help them.
    expect(find.byKey(const ValueKey('host-answer-retry')), findsNothing);
    await tap(tester, 'host-answer-done');
    expect(find.byKey(const ValueKey('host-sort-review')), findsOneWidget);
  });

  testWidgets('what did not go through can be sent again', (tester) async {
    await open(tester);
    await tap(tester, 'host-sort-application-tara-letIn');
    applications.answer();
    await pumpFeatureUi(tester);
    await tap(tester, 'host-sort-review');
    applications.answerOutcomes = null;
    await tap(tester, 'host-answer-send');
    expect(
      find.text('This did not go through. Send it again.'),
      findsOneWidget,
    );
    applications.answerOutcomes = const {};
    await tap(tester, 'host-answer-retry');
    expect(applications.answered, hasLength(2));
    expect(find.text('All sent'), findsOneWidget);
    expect(find.text('1 person is in.'), findsOneWidget);
  });

  testWidgets('a form nobody reviews has no Sort', (tester) async {
    await open(tester, purpose: HostFormPurpose.registration);
    expect(find.byType(HostApplicationSortBody), findsNothing);
    expect(find.byType(HostResponsesBody), findsOneWidget);
    expect(find.text('Sort'), findsNothing);
  });
}

HostApplicationDetail _detail(String id) {
  final entry = formEntries.singleWhere(
    (entry) => entry.entryId == 'entry-$id',
  );
  return HostApplicationDetail(
    organizerId: _organizer,
    applicationId: 'application-$id',
    formId: _form,
    formVersionId: 'version-$_form',
    targetKind: 'organizer',
    targetId: null,
    applicantDisplayName: entry.application!.applicantDisplayName,
    reviewStatus: HostApplicationReviewStatus.submitted,
    answers: const [],
    outreach: const HostApplicationOutreach(
      phoneE164: null,
      email: null,
      instagramUrl: null,
      linkedinUrl: null,
    ),
    reviewNote: null,
    assignedReviewerUid: null,
    submittedAt: entry.submittedAt,
    reviewedAt: null,
    revision: 2,
    dataAccessState: 'submittedFormResponse',
  );
}
