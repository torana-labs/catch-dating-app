import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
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

  Future<void> open(
    WidgetTester tester, {
    HostFormPurpose purpose = HostFormPurpose.application,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final forms = SortFormsFake()
      ..show(HostApplicationReviewStatus.submitted, formEntries)
      ..show(HostApplicationReviewStatus.inReview, const []);
    applications = SortApplicationsFake();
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
          ).overrideWith(() => _Editor(purpose)),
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
    expect(notice(tester)!.title, contains('changed this note'));
    expect(find.text('3 left to sort'), findsOneWidget);
    expect(tester.widget<EditableText>(input).controller.text, 'Mine');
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

class _Editor extends HostFormEditorController {
  _Editor(this.purpose);

  final HostFormPurpose purpose;

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) async =>
      HostFormEditorState(
        editor: HostFormEditor(
          form: formSummary(purpose: purpose),
          definition: HostFormDefinition.fromMap({
            'schemaVersion': 1,
            'title': 'Join the Sunday run',
            'description': null,
            'purpose': purpose.name,
            'identityPolicy': 'emailOrPhoneVerified',
            'sections': const <Object?>[],
          }),
          validationIssues: const [],
        ),
      );
}
