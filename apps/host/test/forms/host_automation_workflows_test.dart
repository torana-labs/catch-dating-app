import 'dart:async';

import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/data/read_models/host_form_automation_reads.dart';
import 'package:catch_forms/data/read_models/host_form_summary_reads.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/forms/form_automation_editor.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_kernel/read_model_family.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/firebase/scoped_read_models.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'automation webhook URL shape rejects credentials, fragments and non-HTTPS ports',
    () {
      expect(
        isHostAutomationWebhookUrl('https://example.com/hook?q=1'),
        isTrue,
      );
      for (final value in <String?>[
        null,
        '',
        'http://example.com',
        'https://',
        'https://user:secret@example.com',
        'https://example.com/#fragment',
        'https://example.com:8443',
      ]) {
        expect(isHostAutomationWebhookUrl(value), isFalse, reason: value);
      }
    },
  );

  testWidgets(
    'global editor saves an enabled acceptance webhook and retries the same request',
    (tester) async {
      final forms = _Forms()..failOnce = true;
      var saved = 0;
      await _pump(
        tester,
        forms,
        _Crm(),
        HostFormAutomationEditor(
          organizerId: 'org',
          onSaved: () => saved++,
          onCancel: () {},
        ),
      );
      await tester.enterText(
        _input('automation-name'),
        'Welcome accepted applicants',
      );
      await _choose(tester, 'Action', 'Send signed webhook');
      await tester.ensureVisible(_namedInput('Webhook URL'));
      await tester.enterText(
        _namedInput('Webhook URL'),
        'https://example.com/accepted',
      );
      await tester.ensureVisible(_namedInput('Signing secret'));
      await tester.enterText(_namedInput('Signing secret'), 's' * 32);
      await tester.ensureVisible(find.byType(CatchToggleInput));
      await tester.tap(find.byType(CatchToggleInput));
      await tester.tap(find.text('Save automation'));
      await pumpFeatureUi(tester);
      expect(saved, 0);
      expect(forms.requests, hasLength(1));
      final response = Completer<void>();
      forms.saveWait = response.future;
      await tester.tap(find.text('Save automation'));
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
      expect(saved, 0);
      response.complete();
      await pumpFeatureUi(tester);
      expect(saved, 1);
      expect(forms.requests[0], forms.requests[1]);
      expect(
        forms.last!.trigger,
        HostFormAutomationTrigger.applicationAccepted,
      );
      expect(forms.last!.formId, isNull);
      expect(forms.last!.enabled, isTrue);
      expect(
        forms.actions!.single['webhookUrl'],
        'https://example.com/accepted',
      );
      expect(forms.actions!.single['webhookSecret'], 's' * 32);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('editing preserves a configured secret and expected revision', (
    tester,
  ) async {
    final forms = _Forms();
    final rule = _rule(
      actions: const [
        HostFormAutomationAction(
          actionId: 'hook',
          kind: HostFormAutomationActionKind.signedWebhook,
          tagId: null,
          eventId: null,
          webhookUrl: 'https://example.com/hook',
          webhookSecretConfigured: true,
          channel: null,
        ),
      ],
    );
    await _pump(
      tester,
      forms,
      _Crm(),
      HostFormAutomationEditor(
        organizerId: 'org',
        initialRule: rule,
        onSaved: () {},
        onCancel: () {},
      ),
    );
    expect(_input('automation-secret-hook'), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(_input('automation-secret-hook'))
          .controller
          .text,
      isEmpty,
    );
    await tester.tap(find.text('Save automation'));
    await pumpFeatureUi(tester);
    expect(forms.actions!.single['webhookSecret'], isNull);
    expect(forms.expectedRevision, 3);
    expect(forms.last!.ruleId, 'rule');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'attendance message selection loads older drafts and pins the reviewed revision',
    (tester) async {
      final forms = _Forms();
      final crm = _Crm();
      final rule = _rule(
        trigger: HostFormAutomationTrigger.eventAttended,
        actions: const [
          HostFormAutomationAction(
            actionId: 'message',
            kind: HostFormAutomationActionKind.campaignHandoff,
            tagId: null,
            eventId: null,
            webhookUrl: null,
            webhookSecretConfigured: false,
            channel: 'whatsapp',
          ),
        ],
      );
      await _pump(
        tester,
        forms,
        crm,
        HostFormAutomationEditor(
          organizerId: 'org',
          initialRule: rule,
          onSaved: () {},
          onCancel: () {},
        ),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('automation-delay')),
      );
      await tester.enterText(_input('automation-delay'), '90');
      await tester.ensureVisible(find.text('Load more message drafts'));
      await tester.tap(find.text('Load more message drafts'));
      await pumpFeatureUi(tester);
      await _choose(tester, 'Message draft', 'Follow up · Thanks · Attendees');
      await tester.tap(find.text('Save automation'));
      await pumpFeatureUi(tester);
      expect(crm.pager.loadMoreCalls, 1);
      expect(forms.last!.delayMinutes, 90);
      expect(forms.last!.trigger, HostFormAutomationTrigger.eventAttended);
      expect(forms.actions!.single['campaignId'], 'draft');
      expect(forms.actions!.single['campaignRevision'], 7);
      expect(tester.takeException(), isNull);
    },
  );

  group('A step that hands off to a message', () {
    final rule = _rule(
      actions: const [
        HostFormAutomationAction(
          actionId: 'message',
          kind: HostFormAutomationActionKind.campaignHandoff,
          tagId: null,
          eventId: null,
          webhookUrl: null,
          webhookSecretConfigured: false,
          channel: 'whatsapp',
        ),
      ],
    );
    final failed = find.byKey(const ValueKey('automation-drafts-failed'));
    final empty = find.byKey(const ValueKey('automation-drafts-empty'));
    Widget editor() => HostFormAutomationEditor(
      organizerId: 'org',
      initialRule: rule,
      onSaved: () {},
      onCancel: () {},
    );

    testWidgets('says there is no draft, and nothing about a failure', (
      tester,
    ) async {
      await _pump(
        tester,
        _Forms(),
        _Crm(first: const LivePages(items: [], hasMore: false)),
        editor(),
      );
      expect(empty, findsOneWidget);
      expect(find.text('No message drafts yet'), findsOneWidget);
      expect(failed, findsNothing);
    });

    testWidgets('says a failed read failed, not that there is no draft, and '
        'reads again', (tester) async {
      final crm = _Crm(
        first: const LivePages(items: [], hasMore: false),
        firstFailure: StateError('offline'),
      );
      await _pump(tester, _Forms(), crm, editor());
      expect(failed, findsOneWidget);
      expect(empty, findsNothing);

      final retry = find.descendant(
        of: failed,
        matching: find.text('Try again'),
      );
      await ensureCentered(tester, retry);
      await tester.tap(retry);
      await pumpFeatureUi(tester);
      expect(crm.reads, 2);
      expect(failed, findsNothing);
      expect(empty, findsOneWidget);
    });
  });

  testWidgets('an automation that needs a form says there is none to use', (
    tester,
  ) async {
    await _pump(
      tester,
      _Forms(),
      _Crm(),
      HostFormAutomationEditor(
        organizerId: 'org',
        initialRule: _rule(
          trigger: HostFormAutomationTrigger.responseSubmitted,
        ),
        onSaved: () {},
        onCancel: () {},
      ),
    );
    final none = find.byKey(const ValueKey('automation-no-form'));
    await ensureCentered(tester, none);
    expect(find.text('No published form to use'), findsOneWidget);
    expect(
      find.descendant(of: none, matching: find.text('See forms')),
      findsOneWidget,
    );
  });

  test('Try again reads the rules and runs again after a failure', () async {
    var ruleReads = 0;
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        hostFormsRepositoryProvider.overrideWithValue(_Forms()),
        hostFormAutomationRulesProvider('org', null).overrideWith((ref) {
          ruleReads++;
          return ruleReads == 1
              ? Stream.error(StateError('offline'))
              : Stream.value([_rule()]);
        }),
        hostFormAutomationReadsProvider.overrideWithValue(
          HostFormAutomationReads(_reader()),
        ),
      ],
    );
    addTearDown(container.dispose);
    final provider = hostFormAutomationsControllerProvider('org', null);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    await pumpEventQueue();
    expect(container.read(provider).hasError, isTrue);

    container.read(provider.notifier).retry();
    await pumpEventQueue();
    expect(ruleReads, 2);
    expect(container.read(provider).requireValue.rules.single.name, 'Welcome');
  });

  test(
    'rules and run history are live views; a switch shows before its view',
    () async {
      final forms = _Forms();
      final db = FakeFirebaseFirestore();
      await _seedRule(db, _rule());
      for (var index = 0; index < 51; index++) {
        await db
            .collection('hostFormAutomationRunViews')
            .doc('run-$index')
            .set(_runView('run-$index', createdAtMillis: 1000 - index));
      }
      final container = ProviderContainer(
        overrides: [
          hostFormsRepositoryProvider.overrideWithValue(forms),
          hostFormAutomationReadsProvider.overrideWithValue(
            HostFormAutomationReads(_reader(db)),
          ),
        ],
      );
      addTearDown(container.dispose);
      final provider = hostFormAutomationsControllerProvider('org', null);
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      var state = await container.read(provider.future);
      expect(state.rules.single.enabled, isTrue);
      expect(state.runs, hasLength(50));
      expect(state.runs.first.ruleName, 'Welcome');
      expect(state.canLoadMore, isTrue);
      await container
          .read(provider.notifier)
          .saveRule(
            requestId: 'save-1',
            name: 'Welcome',
            enabled: false,
            trigger: _rule().trigger,
            actions: const [],
            selectedFormId: _rule().formId,
            existing: _rule(),
          );
      // The command's newer revision shows until the view reaches it.
      expect(
        container.read(provider).requireValue.rules.single.enabled,
        isFalse,
      );
      container.read(provider.notifier).loadMore();
      await pumpEventQueue();
      state = await container.read(provider.future);
      expect(state.runs, hasLength(51));
      expect(state.runs.last.runId, 'run-50');
      expect(state.canLoadMore, isFalse);
      // The view catches up with the switch and replaces the saved rule.
      await _seedRule(db, _rule(enabled: false, revision: 4, name: 'Paused'));
      await pumpEventQueue();
      state = await container.read(provider.future);
      expect(state.rules.single.name, 'Paused');
      expect(state.rules.single.enabled, isFalse);
    },
  );
}

Future<void> _seedRule(FakeFirebaseFirestore db, HostFormAutomationRule rule) =>
    db.collection('hostFormAutomationRuleViews').doc(rule.ruleId).set({
      'organizerId': rule.organizerId,
      'ruleId': rule.ruleId,
      'formId': rule.formId,
      'version': 1,
      'row': {
        'ruleId': rule.ruleId,
        'organizerId': rule.organizerId,
        'formId': rule.formId,
        'name': rule.name,
        'enabled': rule.enabled,
        'revision': rule.revision,
        'trigger': rule.trigger.name,
        'triggerEventId': null,
        'delayMinutes': 0,
        'condition': null,
        'actions': <Object?>[],
        'updatedAtMillis': rule.updatedAt.millisecondsSinceEpoch,
      },
    });

Map<String, Object?> _runView(String id, {required int createdAtMillis}) => {
  'organizerId': 'org',
  'runId': id,
  'ruleId': 'rule',
  'formId': null,
  'createdAtMillis': createdAtMillis,
  'ruleName': 'Welcome',
  'version': 1,
  'row': {
    'runId': id,
    'ruleId': 'rule',
    'ruleRevision': 3,
    'responseId': null,
    'sourceId': null,
    'dueAtMillis': null,
    'eventKind': 'applicationAccepted',
    'status': 'succeeded',
    'attemptCount': 1,
    'actionResults': <Object?>[],
    'errorMessage': null,
    'createdAtMillis': createdAtMillis,
    'completedAtMillis': createdAtMillis,
  },
};

Future<void> _pump(
  WidgetTester tester,
  _Forms forms,
  _Crm crm,
  Widget child,
) async {
  await tester.binding.setSurfaceSize(const Size(430, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        hostFormsRepositoryProvider.overrideWithValue(forms),
        hostFormAutomationReadsProvider.overrideWithValue(
          HostFormAutomationReads(_reader()),
        ),
        hostCampaignRepositoryProvider.overrideWithValue(crm),
        hostSavedAudienceFilterOptionsProvider('org').overrideWith(
          (ref) async => const HostSavedAudienceFilterOptions.empty(),
        ),
      ],
      child: MaterialApp(theme: AppTheme.light, home: child),
    ),
  );
  await pumpFeatureUi(tester);
}

Finder _input(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(EditableText),
);
Future<void> _choose(WidgetTester tester, String field, String value) async {
  final anchor = find.byWidgetPredicate(
    (widget) => widget is CatchField && widget.title == field,
  );
  // Typing scrolls its caret into view on the next frame, and a menu closes
  // when its page scrolls.
  await pumpFeatureUi(tester);
  await ensureCentered(tester, anchor);
  await tester.tap(anchor);
  await pumpFeatureUi(tester);
  await tester.tap(
    find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is CatchMenu<Object?> && widget.builder == null,
      ),
      matching: find.text(value),
    ),
  );
  await pumpFeatureUi(tester);
}

class _UnusedFunctions extends Fake implements FirebaseFunctions {}

class _Forms extends HostFormsRepository {
  _Forms()
    : super(
        _UnusedFunctions(),
        summaries: HostFormSummaryReads(_reader()),
        responses: HostResponseSummaryReads(_reader()),
      );
  final requests = <String>[];
  bool failOnce = false;
  Future<void>? saveWait;
  HostFormAutomationRule? last;
  List<Map<String, Object?>>? actions;
  int? expectedRevision;
  @override
  Future<HostFormAutomationRule> saveAutomation({
    required String organizerId,
    required String? formId,
    required String requestId,
    required String name,
    required bool enabled,
    required HostFormAutomationTrigger trigger,
    required List<Map<String, Object?>> actions,
    String? ruleId,
    int? expectedRevision,
    Map<String, Object?>? condition,
    String? triggerEventId,
    int delayMinutes = 0,
  }) async {
    requests.add(requestId);
    if (saveWait != null) await saveWait;
    this.actions = actions;
    this.expectedRevision = expectedRevision;
    if (failOnce) {
      failOnce = false;
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'Try again',
      );
    }
    return last = HostFormAutomationRule(
      ruleId: ruleId ?? 'created',
      organizerId: organizerId,
      formId: formId,
      name: name,
      enabled: enabled,
      revision: 4,
      trigger: trigger,
      triggerEventId: triggerEventId,
      delayMinutes: delayMinutes,
      condition: condition,
      actions: const [],
      updatedAt: DateTime(2026, 9, 3),
    );
  }

  @override
  Future<HostFormAutomationRule> setAutomationEnabled({
    required String organizerId,
    required String ruleId,
    required int expectedRevision,
    required bool enabled,
  }) async => last = _rule(enabled: enabled, revision: expectedRevision + 1);
}

class _Crm extends HostCampaignRepository {
  _Crm({LivePages<HostCampaignSendSummary>? first, this.firstFailure})
    : pager = _DraftPager(first ?? const LivePages(items: [], hasMore: true)),
      super(_UnusedFunctions(), summaries: _reader());
  final _DraftPager pager;

  /// Fails the first read, once.
  Object? firstFailure;
  int reads = 0;
  @override
  LivePager<HostCampaignSendSummary> watchDraftCampaigns(
    String organizerId, {
    int pageSize = 50,
  }) {
    reads++;
    final failure = firstFailure;
    firstFailure = null;
    return failure == null ? pager : _FailedPager(failure);
  }

  @override
  Future<HostCampaign> getCampaignReport(
    String organizerId,
    String campaignId,
  ) async => HostCampaign(
    organizerId: organizerId,
    campaignId: campaignId,
    status: 'draft',
    revision: 7,
    audienceCounts: const HostCampaignCounts({}),
    deliveryCounts: const HostCampaignCounts({}),
    senderStatus: 'active',
    templateStatus: 'APPROVED',
    canApprove: false,
    canDispatch: false,
    blockers: const {},
  );
}

HostFormAutomationRule _rule({
  bool enabled = true,
  int revision = 3,
  String name = 'Welcome',
  HostFormAutomationTrigger trigger =
      HostFormAutomationTrigger.applicationAccepted,
  List<HostFormAutomationAction> actions = const [],
}) => HostFormAutomationRule(
  ruleId: 'rule',
  organizerId: 'org',
  formId: null,
  name: name,
  enabled: enabled,
  revision: revision,
  trigger: trigger,
  condition: null,
  actions: actions,
  updatedAt: DateTime(2026, 9, 3),
);

Finder _namedInput(String title) => find.descendant(
  of: find.byWidgetPredicate((w) => w is CatchField && w.title == title),
  matching: find.byType(EditableText),
);

class _FailedPager implements LivePager<HostCampaignSendSummary> {
  _FailedPager(this.failure);
  final Object failure;

  @override
  Stream<LivePages<HostCampaignSendSummary>> get pages => Stream.error(failure);

  @override
  void loadMore() {}
}

/// The first page is [first]; the second page holds one draft.
class _DraftPager implements LivePager<HostCampaignSendSummary> {
  _DraftPager(this.first);
  final LivePages<HostCampaignSendSummary> first;
  final _controller = StreamController<LivePages<HostCampaignSendSummary>>();
  var loadMoreCalls = 0;

  @override
  Stream<LivePages<HostCampaignSendSummary>> get pages {
    _controller.add(first);
    return _controller.stream;
  }

  @override
  void loadMore() {
    loadMoreCalls++;
    _controller.add(
      LivePages(
        items: [
          HostCampaignSendSummary(
            campaignId: 'draft',
            name: 'Follow up',
            status: 'draft',
            savedAudienceId: 'audience',
            savedAudienceName: 'Attendees',
            segments: const {},
            templateId: 'template',
            templateName: 'Thanks',
            audienceCounts: const HostCampaignCounts({}),
            deliveryCounts: const HostCampaignCounts({}),
            scheduledAt: null,
            dispatchedAt: null,
            activityAt: DateTime(2026),
          ),
        ],
        hasMore: false,
      ),
    );
  }
}

ScopedReadModelReader _reader([FakeFirebaseFirestore? db]) =>
    ScopedReadModelReader(
      db ?? FakeFirebaseFirestore(),
      family: hostReadModels,
      actorId: () => 'host',
    );
