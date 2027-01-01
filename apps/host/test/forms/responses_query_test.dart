import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/data/host_response_query_repository.dart';
import 'package:catch_forms/domain/forms/host_form_export.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_response_query.dart';
import 'package:catch_host_app/forms/host_form_response_query_controller.dart';
import 'package:catch_host_app/forms/host_response_export_controller.dart';
import 'package:catch_host_app/forms/responses_query_body.dart';
import 'package:catch_host_app/forms/responses_query_editor.dart';
import 'package:catch_host_app/forms/responses_query_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/forms/forms_fixtures.dart';

class _Workspace {
  final gateway = _Query();
  final exports = _Exports();
  final opened = <String>[];
  final offered = <HostResponseQueryController>[];
  final downloads = <Uri>[];
  var exited = 0;
}

Future<_Workspace> _pump(WidgetTester tester) async {
  final calls = _Workspace();
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        hostResponseQueryGatewayProvider.overrideWithValue(calls.gateway),
        hostResponseExportGatewayProvider.overrideWithValue(calls.exports),
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'manager')),
        ),
        externalUrlLauncherProvider.overrideWithValue((
          uri, {
          LaunchMode mode = LaunchMode.platformDefault,
        }) async {
          calls.downloads.add(uri);
          return true;
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HostResponsesQueryWorkspace(
          organizerId: 'org',
          formId: 'form',
          versionId: 'form_v1',
          accountId: 'manager',
          now: formsNow,
          onExit: () => calls.exited++,
          onOpenResponse: calls.opened.add,
          onOffer: calls.offered.add,
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return calls;
}

void main() {
  group('Filter by answers', () {
    testWidgets('lists the version, its count and rows; a row opens, and '
        'picks once several are picked', (tester) async {
      final calls = await _pump(tester);
      const row = ValueKey('query-response-response-0');
      const offer = ValueKey('response-query-offer');
      const pick = ValueKey('response-query-pick');

      expect(
        find.text('Published version 1 · All review statuses'),
        findsOneWidget,
      );
      expect(find.text('6 answers'), findsOneWidget);
      expect(find.text('Maya Kapoor'), findsOneWidget);
      expect(calls.gateway.requests.single.statuses, {'submitted'});

      await tester.tap(find.byKey(row));
      expect(calls.opened, ['response-0']);
      expect(find.byKey(offer), findsNothing);

      await tester.tap(find.byKey(pick));
      await pumpFeatureUi(tester);
      expect(find.text('Pick up to 25 people'), findsOneWidget);
      await tester.tap(find.byKey(offer));
      expect(calls.offered, isEmpty);

      await tester.tap(find.byKey(row));
      await pumpFeatureUi(tester);
      expect(calls.opened, ['response-0']);
      expect(find.text('1 picked'), findsOneWidget);
      await tester.tap(find.byKey(offer));
      expect(calls.offered.single.selectionIntent?.ids, ['response-0']);

      // Who is picked stays while an answer is read in between.
      await tester.tap(find.byKey(pick));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(row));
      expect(calls.opened, ['response-0', 'response-0']);
      expect(calls.offered.single.view.selectedIds, {'response-0'});
      await tester.tap(find.byKey(const ValueKey('response-query-unpick')));
      await pumpFeatureUi(tester);
      expect(find.byKey(offer), findsNothing);
      expect(calls.offered.single.view.selectedIds, isEmpty);
    });

    testWidgets('back closes the filter, not the form’s answers', (
      tester,
    ) async {
      final calls = await _pump(tester);
      await tester.binding.handlePopRoute();
      expect(calls.exited, 1);
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(calls.exited, 2);
    });

    testWidgets('loads the next page under the rows', (tester) async {
      final calls = await _pump(tester);

      await tester.ensureVisible(
        find.byKey(const ValueKey('response-query-more')),
      );
      await tester.tap(find.byKey(const ValueKey('response-query-more')));
      await pumpFeatureUi(tester);

      expect(find.text('Kabir Sen'), findsOneWidget);
      expect(calls.gateway.requests.last.cursor, 'page-2');
      expect(find.byKey(const ValueKey('response-query-more')), findsNothing);
    });

    testWidgets('sorts by a sortable answer in either direction', (
      tester,
    ) async {
      final calls = await _pump(tester);

      await tester.tap(find.byKey(const ValueKey('response-query-sort')));
      await pumpFeatureUi(tester);
      expect(find.text('Age · Ascending'), findsOneWidget);
      expect(find.text('Age · Descending'), findsOneWidget);
      await tester.tap(find.text('Age · Ascending'));
      await pumpFeatureUi(tester);

      expect(calls.gateway.requests.last.sort.questionId, 'age');
      expect(calls.gateway.requests.last.sort.direction, 'asc');
    });

    testWidgets('applies an answer filter and clears it', (tester) async {
      final calls = await _pump(tester);

      await tester.tap(find.byKey(const ValueKey('response-query-filter')));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(const ValueKey('response-add-condition-')));
      await pumpFeatureUi(tester);
      await tester.enterText(
        find.byKey(const ValueKey('response-value-0-null')),
        '30',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(const ValueKey('response-query-apply')));
      await pumpFeatureUi(tester);

      final predicate =
          calls.gateway.requests.last.predicate! as HostResponseGroup;
      final condition = predicate.children.single as HostResponseCondition;
      expect(condition.questionId, 'age');
      expect(condition.operator, HostResponseOperator.numberGte);
      expect(condition.value, 30);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('response-query-filter')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Filter, 1 filter'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('response-query-filter')));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(const ValueKey('response-query-reset')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('response-query-apply')));
      await pumpFeatureUi(tester);
      expect(calls.gateway.requests.last.predicate, isNull);
    });

    testWidgets('exports what the filter matches and opens the file', (
      tester,
    ) async {
      final calls = await _pump(tester);

      await tester.tap(find.byKey(const ValueKey('response-query-menu')));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Export CSV'));
      await pumpFeatureUi(tester);

      expect(calls.exports.calls.single.format, HostFormExportFormat.csv);
      expect(calls.exports.calls.single.expectedResultHash, 'result-hash');
      final file = Uri.parse('https://catch.example/export.csv');
      expect(calls.downloads, [file]);

      expect(find.text('Your file is ready.'), findsOneWidget);
      await tester.tap(find.text('Open file'));
      await pumpFeatureUi(tester);
      expect(calls.downloads, [file, file]);

      // That file is done: another order starts over with nothing waiting.
      await tester.tap(find.byKey(const ValueKey('response-query-sort')));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Oldest first'));
      await pumpFeatureUi(tester);
      expect(
        find.byKey(const ValueKey('response-export-status')),
        findsNothing,
      );
    });
  });

  group('what the page says', () {
    Future<void> show(
      WidgetTester tester, {
      HostResponseQueryStatus status = HostResponseQueryStatus.ready,
      Object? error,
      HostResponseExportView? export,
      int people = 2,
      Set<String> picked = const {},
      bool picking = false,
      ValueChanged<String>? onToggle,
      ValueChanged<HostFormExportFormat>? onExport,
    }) {
      final ids = [for (var i = 0; i < people; i++) 'response-$i'];
      final row = _page(0).items.first;
      return pumpFormsBody(
        tester,
        HostResponsesQueryBody(
          view: HostResponseQueryView(
            status: status,
            request: null,
            rows: [
              for (final id in ids)
                HostResponseQueryRow(
                  responseId: id,
                  formId: row.formId,
                  formTitle: row.formTitle,
                  versionId: row.versionId,
                  version: row.version,
                  status: row.status,
                  identityKind: row.identityKind,
                  identity: row.identity,
                  sourceLinkId: null,
                  submittedAt: row.submittedAt,
                  withdrawnAt: null,
                ),
            ],
            total: people,
            nextCursor: 'more',
            availableIds: ids.toSet(),
            selectedIds: picked,
            error: error,
          ),
          version: 1,
          sortLabel: 'Newest first',
          filterCount: 0,
          now: formsNow,
          onSort: () {},
          onFilter: () {},
          onRefresh: () {},
          onOpen: (_) {},
          onToggle: onToggle ?? (_) {},
          onLoadMore: () {},
          picking: picking,
          onPicking: () {},
          export: export,
          onExport: onExport,
          onRetryExport: () {},
          onOpenExport: () {},
        ),
      );
    }

    for (final (status, says, button) in [
      (
        HostResponseQueryStatus.failure,
        'These answers didn’t load',
        'Try again',
      ),
      (
        HostResponseQueryStatus.budgetExceeded,
        'Wait a minute and try again, or look through the answers in the list.',
        'Try again',
      ),
      (
        HostResponseQueryStatus.stale,
        'The answers changed. Refresh, then check who you picked.',
        'Refresh',
      ),
      (HostResponseQueryStatus.empty, 'No answers match', 'Refresh'),
      (
        HostResponseQueryStatus.permissionLost,
        'You can’t see these answers any more.',
        null,
      ),
    ]) {
      testWidgets('${status.name} says what to do next', (tester) async {
        await show(tester, status: status);
        expect(find.text(says), findsOneWidget);
        expect(find.text('Maya Kapoor'), findsNothing);
        if (button != null) expect(find.text(button), findsOneWidget);
      });
    }

    testWidgets('a next page that fails keeps the list', (tester) async {
      await show(tester, error: StateError('offline'));
      expect(find.text('Maya Kapoor'), findsNWidgets(2));
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('a 26th person cannot be picked', (tester) async {
      final toggled = <String>[];
      await show(
        tester,
        people: 26,
        picking: true,
        picked: {for (var i = 0; i < 25; i++) 'response-$i'},
        onToggle: toggled.add,
      );
      for (final id in ['response-25', 'response-24']) {
        final row = find.byKey(ValueKey('query-response-$id'));
        await tester.ensureVisible(row);
        await tester.tap(row);
      }
      expect(toggled, ['response-24']);
    });

    testWidgets('an export says how it went', (tester) async {
      HostResponseExportView export(
        HostResponseExportStatus status, {
        HostFormExportStatus? receipt,
      }) => HostResponseExportView(
        status,
        receipt: receipt == null
            ? null
            : HostFormExportReceipt(
                exportId: 'export',
                status: receipt,
                format: HostFormExportFormat.xlsx,
                rowCount: 2,
                downloadUrl: null,
                expiresAt: formsNow,
                errorMessage: null,
              ),
      );
      final again = <HostFormExportFormat>[];

      await show(
        tester,
        export: export(
          HostResponseExportStatus.failure,
          receipt: HostFormExportStatus.failed,
        ),
        onExport: again.add,
      );
      expect(find.text('Your file wasn’t made. Try again.'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(again, [HostFormExportFormat.xlsx]);

      // Nobody asked for a file: only the look for an earlier one failed.
      await show(tester, export: export(HostResponseExportStatus.failure));
      expect(find.text('Your file wasn’t made. Try again.'), findsNothing);

      await show(tester, export: export(HostResponseExportStatus.stale));
      expect(
        find.text(
          'The answers changed, so no file was made. '
          'Refresh, then export again.',
        ),
        findsOneWidget,
      );

      await show(tester, export: export(HostResponseExportStatus.pending));
      expect(find.textContaining('still making your file'), findsOneWidget);
    });
  });

  group('Answer filter editor', () {
    testWidgets('a choice condition picks choices and a group nests once', (
      tester,
    ) async {
      HostResponsePredicate? applied;
      await pumpFormsBody(
        tester,
        ProviderScope(
          child: CatchPageBody.screen(
            child: HostResponsesQueryEditor(
              fields: [_fields.last],
              initial: null,
              onApply: (predicate) => applied = predicate,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('response-add-group')));
      await pumpFeatureUi(tester);
      expect(find.byKey(const ValueKey('response-add-group')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('response-add-condition-0')),
        findsOneWidget,
      );
      await tester.tap(find.text('Delhi'));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(const ValueKey('response-query-apply')));
      await pumpFeatureUi(tester);

      final root = applied! as HostResponseGroup;
      final group = root.children.single as HostResponseGroup;
      expect(group.match, HostResponseMatch.any);
      expect((group.children.single as HostResponseCondition).values, [
        'delhi',
      ]);
    });

    testWidgets('an incomplete condition is not applied', (tester) async {
      HostResponsePredicate? applied;
      await pumpFormsBody(
        tester,
        ProviderScope(
          child: CatchPageBody.screen(
            child: HostResponsesQueryEditor(
              fields: [_fields.last],
              initial: null,
              onApply: (predicate) => applied = predicate,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('response-add-condition-')));
      await pumpFeatureUi(tester);
      await tester.tap(find.byKey(const ValueKey('response-query-apply')));
      await pumpFeatureUi(tester);

      expect(applied, isNull);
    });
  });
}

class _Query implements HostResponseQueryGateway {
  final requests = <HostResponseQueryRequest>[];

  @override
  Future<HostResponseQueryPage> query(HostResponseQueryRequest request) async {
    requests.add(request);
    return _page(request.cursor == null ? 0 : 3);
  }
}

class _Exports implements HostResponseExportGateway {
  final calls = <HostResponseExportCommand>[];

  @override
  Future<HostResponseExportCommand?> pending({
    required String accountId,
    required String organizerId,
    required String formId,
  }) async => null;

  @override
  Future<HostFormExportReceipt> execute(
    HostResponseExportCommand command,
  ) async {
    calls.add(command);
    return HostFormExportReceipt(
      exportId: 'formexport_fixture',
      status: HostFormExportStatus.completed,
      format: command.format,
      rowCount: 6,
      downloadUrl: 'https://catch.example/export.csv',
      expiresAt: DateTime.fromMillisecondsSinceEpoch(1000000),
      errorMessage: null,
    );
  }
}

const _fields = [
  HostResponseQueryField(
    questionId: 'age',
    label: 'Age',
    kind: 'number',
    operators: {HostResponseOperator.numberGte},
    sortable: true,
    options: {},
  ),
  HostResponseQueryField(
    questionId: 'city',
    label: 'City',
    kind: 'singleChoice',
    operators: {HostResponseOperator.choiceAny},
    sortable: false,
    options: {'delhi': 'Delhi', 'mumbai': 'Mumbai'},
  ),
];

HostResponseQueryPage _page(int start) => HostResponseQueryPage(
  form: const HostResponseQueryForm(
    formId: 'form',
    title: 'Saturday Social',
    versionId: 'form_v1',
    version: 1,
  ),
  items: [
    for (var i = start; i < start + 3; i++)
      HostResponseQueryRow(
        responseId: 'response-$i',
        formId: 'form',
        formTitle: 'Saturday Social',
        versionId: 'form_v1',
        version: 1,
        status: HostFormResponseStatus.submitted,
        identityKind: HostFormResponseIdentityKind.phoneVerified,
        identity: HostFormResponseIdentity(
          displayName: [
            'Maya Kapoor',
            'Rohan Mehta',
            'Aisha Khan',
            'Dev Shah',
            'Nia Rao',
            'Kabir Sen',
          ][i],
          email: null,
          phoneE164: null,
          origin: HostFormDataOrigin.respondentGranted,
        ),
        sourceLinkId: null,
        submittedAt: DateTime.utc(2026, 9, 25, 10, i),
        withdrawnAt: null,
      ),
  ],
  nextCursor: start == 0 ? 'page-2' : null,
  total: 6,
  selectedIds: {for (var i = 0; i < 6; i++) 'response-$i'},
  queryHash: 'query-hash',
  resultHash: 'result-hash',
  fieldCatalog: _fields,
);
