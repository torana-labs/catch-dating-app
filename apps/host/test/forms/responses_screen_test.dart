import 'dart:async';

import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/host_applications_controller.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/response_screen.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_filter_sheet.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/forms/forms_fixtures.dart';

const _pace = HostFormResponseFilterOption(
  questionId: 'pace',
  label: 'Your easy pace',
  options: {'easy': 'Easy', 'steady': 'Steady', 'brisk': 'Brisk'},
);

void main() {
  group('Responses filters', () {
    testWidgets('the heading says which answers these are, with their order '
        'and what narrows them', (tester) async {
      var sorted = 0;
      var opened = 0;
      await pumpFormsBody(
        tester,
        HostResponsesBody(
          state: HostResponsesState(
            status: HostResponsesStatus.content,
            filter: HostResponsesFilter.all,
            entries: formEntries,
            oldestFirst: true,
            filterCount: 1,
            filterSummary: 'Your easy pace: Easy',
            version: const HostResponsesVersion(published: 3, selected: 3),
          ),
          now: formsNow,
          onSearch: (_) {},
          onOpen: (_) {},
          onLoadMore: () {},
          onSort: () => sorted++,
          onFilters: () => opened++,
        ),
      );

      expect(find.text('All answers'), findsOneWidget);
      expect(find.bySemanticsLabel('Filter, 1 on'), findsOneWidget);
      // What it is narrowed to says more than the version it is narrowed in.
      expect(find.text('Your easy pace: Easy'), findsOneWidget);
      expect(find.textContaining('Published version'), findsNothing);
      // Coming through the form itself is no news.
      expect(find.textContaining('${Brand.name} form'), findsNothing);

      await tester.tap(find.text('Oldest first'));
      await tester.tap(find.text('Filter'));
      await tester.pump();
      expect([sorted, opened], [1, 1]);
    });

    testWidgets('a list of one status says it once, over the list', (
      tester,
    ) async {
      for (final filter in [
        HostResponsesFilter.all,
        HostResponsesFilter.submitted,
      ]) {
        await pumpFormsBody(
          tester,
          HostResponsesBody(
            state: HostResponsesState(
              status: HostResponsesStatus.content,
              filter: filter,
              entries: [formEntries.first],
            ),
            now: formsNow,
            onSearch: (_) {},
            onOpen: (_) {},
            onLoadMore: () {},
          ),
        );
        expect(find.text('New'), findsOneWidget);
      }
    });

    testWidgets('a narrowed list with no answers says nothing matches', (
      tester,
    ) async {
      await pumpFormsBody(
        tester,
        HostResponsesBody(
          state: const HostResponsesState(
            status: HostResponsesStatus.content,
            filter: HostResponsesFilter.declined,
            filterCount: 1,
          ),
          now: formsNow,
          onSearch: (_) {},
          onOpen: (_) {},
          onLoadMore: () {},
        ),
      );

      expect(find.text('No answers match'), findsOneWidget);
      expect(find.text('No answers yet'), findsNothing);
    });
  });

  group('Filter sheet', () {
    testWidgets('lists every status with its count, and the question of '
        'its own', (tester) async {
      final chosen = <HostResponsesFilter>[];
      var asked = 0;
      await pumpFormsBody(
        tester,
        CatchPageBody.screen(
          child: HostResponsesFilterSheet(
            status: HostResponsesFilter.submitted,
            counts: const {
              HostResponsesFilter.submitted: 4,
              HostResponsesFilter.offered: 2,
            },
            onStatus: chosen.add,
            version: null,
            options: const [],
            answers: const {},
            onVersion: (_) {},
            onAnswers: (_, _) {},
            onReset: null,
            onOpenQuery: () => asked++,
          ),
        ),
      );

      for (final status in HostResponsesFilter.values) {
        expect(
          find.byKey(ValueKey('response-status-${status.name}')),
          findsOneWidget,
        );
      }
      expect(find.text('4'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('response-status-offered')));
      await tester.tap(find.byKey(const ValueKey('host-responses-query')));
      expect(chosen, [HostResponsesFilter.offered]);
      expect(asked, 1);
    });

    testWidgets('chooses a version, then answers, and resets', (tester) async {
      final versions = <int?>[];
      final answers = <String>[];
      var reset = 0;
      await pumpFormsBody(
        tester,
        CatchPageBody.screen(
          child: HostResponsesFilterSheet(
            version: const HostResponsesVersion(published: 3, selected: 3),
            options: const [_pace],
            answers: const {
              'pace': {'easy'},
            },
            onVersion: versions.add,
            onAnswers: (question, values) =>
                answers.add('$question:${(values.toList()..sort()).join(',')}'),
            onReset: () => reset++,
          ),
        ),
      );

      Future<void> pick(String version) async {
        await tester.tap(find.byKey(const ValueKey('response-version')));
        await pumpFeatureUi(tester);
        await tester.tap(find.text(version));
        await pumpFeatureUi(tester);
      }

      await pick('All versions');
      await pick('Version 2');
      await tester.tap(find.text('Brisk'));
      await tester.tap(find.text('Easy'));
      await tester.tap(find.text('Reset all'));

      expect(versions, [null, 2]);
      expect(answers, ['pace:brisk,easy', 'pace:']);
      expect(reset, 1);
    });

    testWidgets('takes only as many answers as the server does, and says so', (
      tester,
    ) async {
      final max = CatchContractConstraints
          .listOrganizerFormResponsesCallablePayloadAnswerFiltersItemsValues
          .maxItems!;
      final values = [for (var i = 0; i <= max; i++) 'choice $i'];
      var chosen = 0;
      await pumpFormsBody(
        tester,
        CatchPageBody.screen(
          child: HostResponsesFilterSheet(
            version: const HostResponsesVersion(published: 3, selected: 3),
            options: [
              HostFormResponseFilterOption(
                questionId: 'many',
                label: 'Many',
                options: {for (final value in values) value: value},
              ),
            ],
            answers: {'many': values.take(max).toSet()},
            onVersion: (_) {},
            onAnswers: (_, _) => chosen++,
            onReset: null,
          ),
        ),
      );
      await tester.tap(find.textContaining('choice 0'));
      await pumpFeatureUi(tester);
      await tester.enterText(find.byType(EditableText), 'choice $max');
      await pumpFeatureUi(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(CatchMultiChoiceSheet<String>),
          matching: find.widgetWithText(CatchCheckboxInput, 'choice $max'),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Pick up to $max.'), findsWidgets);
      expect(chosen, 0);
    });

    testWidgets('the oldest of many versions can be found', (tester) async {
      final versions = <int?>[];
      await pumpFormsBody(
        tester,
        CatchPageBody.screen(
          child: HostResponsesFilterSheet(
            version: const HostResponsesVersion(published: 60, selected: 60),
            options: const [],
            answers: const {},
            onVersion: versions.add,
            onAnswers: (_, _) {},
            onReset: null,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('response-version')));
      await pumpFeatureUi(tester);
      await tester.enterText(find.byType(EditableText), '4');
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Version 4'));
      await pumpFeatureUi(tester);
      expect(versions, [4]);
    });

    testWidgets('every version hides the answer filters', (tester) async {
      await pumpFormsBody(
        tester,
        CatchPageBody.screen(
          child: HostResponsesFilterSheet(
            version: const HostResponsesVersion(published: 3),
            options: const [_pace],
            answers: const {},
            onVersion: (_) {},
            onAnswers: (_, _) {},
            onReset: null,
          ),
        ),
      );

      expect(find.text('Your easy pace'), findsNothing);
    });
  });

  group('Stepping through the list', () {
    final entries = [
      formEntry(id: 'a', name: 'A'),
      formEntry(id: 'b', name: 'B'),
      formEntry(id: 'c', name: 'C'),
    ];
    const request = HostFormResponseListRequest(organizerId: 'lantern-lane');

    test('steps either side of the answer', () {
      const queue = HostResponsesQueue(
        request: request,
        entryId: 'entry-b',
        index: 1,
      );
      expect(queue.targetIndex(entries, -1), 0);
      expect(queue.targetIndex(entries, 1), 2);
    });

    test('steps from where the answer was once it leaves the list', () {
      const queue = HostResponsesQueue(
        request: request,
        entryId: 'entry-gone',
        index: 1,
      );
      expect(queue.targetIndex(entries, 1), 1);
      expect(queue.targetIndex(entries, -1), 0);
      const last = HostResponsesQueue(
        request: request,
        entryId: 'entry-gone',
        index: 5,
      );
      expect(last.targetIndex(entries, -1, hasMore: false), 2);
    });
  });

  Future<List<(String, Object?)>> openFirst(
    WidgetTester tester, {
    HostApplicationsController? applications,
  }) async {
    final entries = [
      formEntry(id: 'a', name: 'A'),
      formEntry(id: 'b', name: 'B'),
    ];
    const request = HostFormResponseListRequest(
      organizerId: 'org-1',
      includeApplications: true,
    );
    final opened = <(String, Object?)>[];
    final router = GoRouter(
      initialLocation: '/application/application-a',
      initialExtra: const HostResponsesQueue(
        request: request,
        entryId: 'entry-a',
        index: 0,
      ),
      routes: [
        GoRoute(
          path: '/offer/:responseId',
          name: Routes.hostResponseOfferScreen.name,
          builder: (_, _) => const Text('the offer'),
        ),
        GoRoute(
          path: '/application/:applicationId',
          name: Routes.hostApplicationDetailScreen.name,
          builder: (context, state) {
            opened.add((state.pathParameters['applicationId']!, state.extra));
            return HostResponseScreen.application(
              organizerId: 'org-1',
              applicationId: state.pathParameters['applicationId']!,
              queue: state.extra as HostResponsesQueue?,
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (applications != null) ...[
            hostApplicationsControllerProvider.overrideWithValue(applications),
            for (final id in ['application-a', 'application-b'])
              hostFormResponseDetailProvider(
                organizerId: 'org-1',
                responseId: 'response-$id',
              ).overrideWith((_) async => _response(id)),
          ],
          for (final id in ['application-a', 'application-b'])
            hostApplicationDetailProvider('org-1', id).overrideWith(
              (_) => Stream.value(
                _application(id, answered: applications != null),
              ),
            ),
          hostFormResponsesControllerProvider(
            request,
          ).overrideWith(() => _Responses(entries)),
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

    return opened;
  }

  Finder step(String way) => find.byKey(ValueKey('host-response-$way'));

  testWidgets('Next answer opens the next application in place', (
    tester,
  ) async {
    final opened = await openFirst(tester);
    final previous = tester.widget<CatchIconAction>(
      find.byKey(const ValueKey('host-response-previous')),
    );
    expect(previous.onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('host-response-next')));
    await pumpFeatureUi(tester);

    expect(opened.last.$1, 'application-b');
    expect((opened.last.$2! as HostResponsesQueue).index, 1);
    final next = tester.widget<CatchIconAction>(
      find.byKey(const ValueKey('host-response-next')),
    );
    expect(next.onPressed, isNull);
  });

  testWidgets('Next answer waits for the decision, and stays when it fails', (
    tester,
  ) async {
    final applications = _Applications();
    final opened = await openFirst(tester, applications: applications);
    final l10n = tester.element(find.byType(HostResponseScreen)).l10n;
    for (final (saved, page) in [
      (false, 'application-a'),
      (true, 'application-b'),
    ]) {
      await tester.tap(find.text(l10n.hostFormsReviewNotNow));
      await tester.pump();
      await tester.tap(step('next'));
      await tester.pump();
      expect(opened.last.$1, 'application-a');
      applications.answer(saved: saved);
      await pumpFeatureUi(tester);
      expect(opened.last.$1, page);
      expect(find.byType(CatchNotice), saved ? findsNothing : findsOneWidget);
    }
  });

  testWidgets('an offer opens although Next answer was pressed meanwhile', (
    tester,
  ) async {
    final applications = _Applications();
    final opened = await openFirst(tester, applications: applications);
    final l10n = tester.element(find.byType(HostResponseScreen)).l10n;
    await tester.tap(find.text(l10n.hostFormsResponseOffer));
    await tester.pump();
    await tester.tap(step('next'));
    applications.answer(saved: true);
    await pumpFeatureUi(tester);
    expect(find.text('the offer'), findsOneWidget);
    expect(opened.last.$1, 'application-a');
  });
}

HostFormResponseDetail _response(String applicationId) =>
    HostFormResponseDetail(
      applicationId: applicationId,
      response: HostFormResponseSummary(
        responseId: 'response-$applicationId',
        formId: 'form-1',
        formTitle: 'Form',
        versionId: 'version-1',
        version: 1,
        status: HostFormResponseStatus.submitted,
        identityKind: HostFormResponseIdentityKind.phoneVerified,
        identity: const HostFormResponseIdentity(
          displayName: 'Tara',
          email: null,
          phoneE164: null,
          origin: HostFormDataOrigin.respondentGranted,
        ),
        sourceLinkId: null,
        sourceLabel: null,
        submittedAt: DateTime(2026, 9),
        withdrawnAt: null,
        highlights: const [],
        conversionKinds: const {},
      ),
      contactId: 'person-1',
      answers: const [],
      consentVersion: 'v1',
      completionMillis: 1,
    );

class _Applications extends Fake implements HostApplicationsController {
  var _answer = Completer<HostApplicationReviewResult>();

  void answer({required bool saved}) {
    saved
        ? _answer.complete(_Reviewed())
        : _answer.completeError(StateError('offline'));
    _answer = Completer();
  }

  @override
  Future<HostApplicationReviewResult> reviewApplication({
    required String organizerId,
    required String applicationId,
    required int expectedRevision,
    required HostApplicationReviewStatus reviewStatus,
    String? reviewNote,
  }) => _answer.future;
}

class _Reviewed extends Fake implements HostApplicationReviewResult {}

class _Responses extends HostFormResponsesController {
  _Responses(this.entries);

  final List<HostFormInboxEntry> entries;

  @override
  Future<HostFormResponsesState> build(HostFormResponseListRequest request) =>
      Future.value(
        HostFormResponsesState(
          responses: const [],
          entries: entries,
          nextCursor: null,
        ),
      );
}

HostApplicationDetail _application(String id, {bool answered = false}) =>
    HostApplicationDetail(
      organizerId: 'org-1',
      applicationId: id,
      sourceResponseId: answered ? 'response-$id' : null,
      formId: 'form-1',
      formVersionId: 'version-1',
      targetKind: 'organizer',
      targetId: null,
      applicantDisplayName: id,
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
      submittedAt: DateTime(2026, 9),
      reviewedAt: null,
      revision: 2,
      contactId: 'person-1',
      dataAccessState: 'submittedFormResponse',
    );
