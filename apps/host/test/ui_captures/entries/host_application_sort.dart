import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/data/host_response_query_repository.dart';
import 'package:catch_forms/data/read_models/host_response_status_counts.dart';
import 'package:catch_forms/domain/forms/host_form_export.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_response_query.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/responses_query_workspace.dart';
import 'package:catch_host_app/forms/responses_screen.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_host_app/forms/sort/widgets/answer_sheet.dart';
import 'package:catch_host_app/forms/sort/widgets/balance_sheet.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/misc.dart' show Override;

import '../../support/forms/application_sort_fakes.dart';
import '../../support/forms/forms_fixtures.dart';

/// An application form's Sort view: the people still to sort, and several of
/// them picked to move together.
final hostApplicationSortCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_application_sort',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _sortOverrides,
    builder: (_) => _sortPage,
  ),
  ScreenCaptureEntry(
    id: 'host_application_answer',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _answerSheet(const HostApplicationAnswerState()),
  ),
  ScreenCaptureEntry(
    id: 'host_application_answer_result',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _answerSheet(
      HostApplicationAnswerState(
        people: _people,
        outcomes: {
          for (final id in _people.keys) id: HostApplicationAnswerOutcome.sent,
          'meera': HostApplicationAnswerOutcome.noContact,
          'kabir': HostApplicationAnswerOutcome.answered,
        },
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_application_balance_sheet',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _balanceSheet(),
  ),
  ScreenCaptureEntry(
    id: 'host_application_sort_picking',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _sortOverrides,
    builder: (_) => _sortPage,
    drive: (tester) async {
      for (final key in [
        'host-sort-pick',
        'host-sort-pick-application-tara',
        'host-sort-pick-application-nikhil',
      ]) {
        final target = find.byKey(ValueKey<String>(key));
        await tester.ensureVisible(target);
        await tester.pump();
        await tester.tap(target);
        await pumpFeatureUi(tester);
      }
    },
  ),
  ScreenCaptureEntry(
    id: 'host_responses_query',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _queryOverrides(),
    builder: (_) => _queryPage,
  ),
  ScreenCaptureEntry(
    id: 'host_responses_query_picking',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _queryOverrides(),
    builder: (_) => _queryPage,
    drive: (tester) async {
      for (final key in const [
        'response-query-pick',
        'query-response-piled-0',
        'query-response-piled-2',
      ]) {
        await tester.tap(find.byKey(ValueKey<String>(key)));
        await pumpFeatureUi(tester);
      }
    },
  ),
];

List<Override> _queryOverrides() => [
  ..._sortOverrides,
  hostResponseQueryGatewayProvider.overrideWithValue(_Answers()),
  hostResponseExportGatewayProvider.overrideWithValue(_NoExports()),
];

/// The answers, narrowed by what people answered.
final _queryPage = HostResponsesQueryWorkspace(
  organizerId: 'org',
  formId: 'join-the-run',
  formTitle: 'Join the Sunday run',
  versionId: 'join-the-run_v2',
  accountId: 'host-1',
  now: formsNow,
  onExit: () {},
  onOpenResponse: (_) {},
  onOffer: (_) {},
);

class _Answers extends Fake implements HostResponseQueryGateway {
  @override
  Future<HostResponseQueryPage> query(HostResponseQueryRequest request) async {
    final ids = [for (var i = 0; i < 8; i++) 'piled-$i'];
    return HostResponseQueryPage(
      form: const HostResponseQueryForm(
        formId: 'join-the-run',
        title: 'Join the Sunday run',
        versionId: 'join-the-run_v2',
        version: 2,
      ),
      items: [
        for (final (index, id) in ids.indexed)
          HostResponseQueryRow(
            responseId: id,
            formId: 'join-the-run',
            formTitle: 'Join the Sunday run',
            versionId: 'join-the-run_v2',
            version: 2,
            status: index == 5
                ? HostFormResponseStatus.withdrawn
                : HostFormResponseStatus.submitted,
            identityKind: HostFormResponseIdentityKind.phoneVerified,
            identity: HostFormResponseIdentity(
              displayName: _piled[index].application!.applicantDisplayName,
              email: null,
              phoneE164: null,
              origin: HostFormDataOrigin.respondentGranted,
            ),
            sourceLinkId: null,
            submittedAt: formsNow.subtract(Duration(hours: 5 + index * 9)),
            withdrawnAt: null,
          ),
      ],
      nextCursor: 'more',
      total: 23,
      selectedIds: {...ids, for (var i = 8; i < 23; i++) 'later-$i'},
      queryHash: 'query',
      resultHash: 'result',
      fieldCatalog: const [
        HostResponseQueryField(
          questionId: 'pace',
          label: 'Your easy pace',
          kind: 'singleChoice',
          operators: {HostResponseOperator.choiceAny},
          sortable: false,
          options: {'steady': 'Steady', 'brisk': 'Brisk'},
        ),
      ],
    );
  }
}

class _NoExports extends Fake implements HostResponseExportGateway {
  @override
  Future<HostResponseExportCommand?> pending({
    required String accountId,
    required String organizerId,
    required String formId,
  }) async => null;
}

const _tally = HostApplicationTally(
  everyone: HostBalanceCount(alreadyIn: 6, letIn: 9, maybe: 7),
  places: 24,
  groups: [
    (
      label: 'Women',
      count: HostBalanceCount(alreadyIn: 3, letIn: 5, maybe: 4),
      goal: 12,
    ),
    (
      label: 'Men',
      count: HostBalanceCount(alreadyIn: 3, letIn: 4, maybe: 3),
      goal: 12,
    ),
  ],
  booked: 8,
);

const _people = <String, HostAnswerPerson>{
  'tara': (name: 'Tara Menon', pile: HostApplicationPile.letIn),
  'meera': (name: 'Meera Joshi', pile: HostApplicationPile.letIn),
  'sana': (name: 'Sana Iyer', pile: HostApplicationPile.letIn),
  'kabir': (name: 'Kabir Anand', pile: HostApplicationPile.letIn),
  'dev': (name: 'Dev Pillai', pile: HostApplicationPile.letIn),
  'leela': (name: 'Leela Shah', pile: HostApplicationPile.letIn),
  'rohan': (name: 'Rohan Das', pile: HostApplicationPile.notNow),
  'ishaan': (name: 'Ishaan Bose', pile: HostApplicationPile.notNow),
};

/// Review and send, and then what became of everyone.
Widget _answerSheet(HostApplicationAnswerState answer) => CatchRoot(
  child: Align(
    alignment: Alignment.bottomCenter,
    child: HostAnswerSheet(
      people: _people,
      toSort: 17,
      maybe: 8,
      tally: _tally.once(),
      answer: answer,
      onSend: (_) {},
      onDone: () {},
    ),
  ),
);

/// What to count by, over the list.
Widget _balanceSheet() => CatchRoot(
  child: Align(
    alignment: Alignment.bottomCenter,
    child: HostBalanceSheet(
      onSave: (_) async {},
      questions: const [
        (
          questionId: 'side',
          label: 'I am joining as',
          options: {'women': 'A woman', 'men': 'A man', 'other': 'Neither'},
        ),
        (
          questionId: 'pace',
          label: 'What pace do you run?',
          options: {'steady': 'Steady', 'brisk': 'Brisk'},
        ),
      ],
      balance: const HostApplicationBalance(
        questionId: 'side',
        goals: {'women': 12, 'men': 12},
      ),
    ),
  ),
);

final _sortPage = HostResponsesScreen(
  organizerId: 'lantern-lane',
  formId: 'join-the-run',
  now: formsNow,
);

/// Three people still to sort; the rest are in a pile already, and six were
/// let in before.
final _piled = <HostFormInboxEntry>[
  for (final (index, name) in const [
    'Meera Joshi',
    'Sana Iyer',
    'Kabir Anand',
    'Dev Pillai',
    'Leela Shah',
    'Arjun Kulkarni',
    'Diya Nair',
    'Farah Khan',
    'Neel Batra',
    'Rohan Das',
    'Anika Sen',
    'Vikram Rao',
    'Zoya Mirza',
    'Om Desai',
    'Ira Bhatt',
    'Yash Gupta',
    'Kiran Thomas',
    'Pooja Reddy',
  ].indexed)
    formEntry(
      id: 'piled-$index',
      name: name,
      pile: index < 9
          ? HostApplicationPile.letIn
          : index < 16
          ? HostApplicationPile.maybe
          : HostApplicationPile.notNow,
    ),
];

final _balance = HostApplicationBalanceRead(
  questions: const [
    (
      questionId: 'side',
      label: 'I am joining as',
      options: {'women': 'Women', 'men': 'Men'},
    ),
  ],
  balance: const HostApplicationBalance(
    questionId: 'side',
    goals: {'women': 12, 'men': 12},
  ),
  people: {
    for (final (index, entry) in _piled.indexed)
      entry.application!.applicationId: (
        alreadyIn: false,
        pile: entry.application!.pile,
        answer: index.isEven ? 'women' : 'men',
      ),
    for (var index = 0; index < 6; index++)
      'application-in-$index': (
        alreadyIn: true,
        pile: null,
        answer: index.isEven ? 'women' : 'men',
      ),
  },
  event: (capacity: 24, booked: 8),
);

final _sortOverrides = [
  uidProvider.overrideWith((ref) => Stream.value('host-1')),
  hostFormsRepositoryProvider.overrideWith(
    (ref) =>
        SortFormsFake(
            scope: const HostFormResponseScope(
              HostFormResponseVersionScope(
                activeVersionId: 'version-join-the-run',
                publishedVersion: 1,
              ),
              [],
            ),
          )
          ..show(HostApplicationReviewStatus.submitted, [
            ...formEntries,
            ..._piled,
          ])
          ..show(HostApplicationReviewStatus.inReview, const []),
  ),
  hostApplicationRepositoryProvider.overrideWith(
    (ref) => SortApplicationsFake()..balance = _balance,
  ),
  hostResponseStatusCountsProvider(
    organizerId: 'lantern-lane',
    formId: 'join-the-run',
  ).overrideWith(
    (ref) async => const HostResponseStatusCounts(
      review: {HostApplicationReviewStatus.submitted: 21},
      offered: 0,
    ),
  ),
  hostFormEditorControllerProvider(
    'lantern-lane',
    'join-the-run',
  ).overrideWith(SortFormEditorFake.new),
];
