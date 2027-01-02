import 'dart:async';
import 'dart:convert';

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
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kept_drafts.dart';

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
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: _namedInput('Signing secret'),
                matching: find.byType(EditableText),
                matchRoot: true,
              ),
            )
            .obscureText,
        isTrue,
      );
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

  testWidgets(
    'a signing secret of 129 characters stays whole and is not sent',
    (tester) async {
      final forms = _Forms();
      await _pump(
        tester,
        forms,
        _Crm(),
        HostFormAutomationEditor(
          organizerId: 'org',
          onSaved: () {},
          onCancel: () {},
        ),
      );
      await tester.enterText(_input('automation-name'), 'Tell our own system');
      await _choose(tester, 'Action', 'Send signed webhook');
      await tester.ensureVisible(_namedInput('Webhook URL'));
      await tester.enterText(
        _namedInput('Webhook URL'),
        'https://example.com/hook',
      );
      await tester.ensureVisible(_namedInput('Signing secret'));
      await tester.enterText(_namedInput('Signing secret'), 's' * 129);
      await tester.tap(find.text('Save automation'));
      await pumpFeatureUi(tester);

      expect(forms.requests, isEmpty);
      expect(
        tester
            .widget<EditableText>(_namedInput('Signing secret'))
            .controller
            .text,
        's' * 129,
      );
      expect(
        find.textContaining('32–128 characters', findRichText: true),
        findsWidgets,
      );

      await tester.ensureVisible(_namedInput('Signing secret'));
      await tester.enterText(_namedInput('Signing secret'), 's' * 128);
      await tester.tap(find.text('Save automation'));
      await pumpFeatureUi(tester);
      expect(forms.actions!.single['webhookSecret'], 's' * 128);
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
      await _choose(tester, 'Delay', '90 min');
      await ensureCentered(tester, find.text('Load more message drafts'));
      await tester.tap(find.text('Load more message drafts'));
      await pumpFeatureUi(tester);
      await _choose(tester, 'Message draft', 'Follow up · Thanks · Attendees');
      // The same draft can be read again after it was edited.
      crm.revision = 8;
      final latest = find.byKey(
        const ValueKey('automation-draft-latest-message'),
      );
      await ensureCentered(tester, latest);
      await tester.tap(latest);
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Save automation'));
      await pumpFeatureUi(tester);
      expect(crm.pager.loadMoreCalls, 1);
      expect(forms.last!.delayMinutes, 90);
      expect(forms.last!.trigger, HostFormAutomationTrigger.eventAttended);
      expect(forms.actions!.single['campaignId'], 'draft');
      expect(forms.actions!.single['campaignRevision'], 8);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a rule comes back without its signing secret, and goes once '
      'saved', (tester) async {
    final phone = MemoryCommandJournalStorage();
    final forms = _Forms();
    Future<void> open() => _pump(
      tester,
      forms,
      _Crm(),
      HostFormAutomationEditor(
        organizerId: 'org',
        onSaved: () {},
        onCancel: () {},
      ),
      phone: phone,
    );
    Future<void> close() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFeatureUi(tester);
    }

    await open();
    await tester.enterText(_input('automation-name'), 'Tell the caterer');
    await _choose(tester, 'Action', 'Send signed webhook');
    await tester.ensureVisible(_namedInput('Webhook URL'));
    await tester.enterText(
      _namedInput('Webhook URL'),
      'https://example.com/caterer',
    );
    await tester.ensureVisible(_namedInput('Signing secret'));
    await tester.enterText(_namedInput('Signing secret'), 'k' * 32);
    await close();
    final kept = await phone.transact(
      'form_drafts',
      (state) => jsonEncode(state),
    );
    expect(kept, contains('caterer'));
    expect(kept, isNot(contains('k' * 32)));

    await open();
    expect(find.text('Tell the caterer'), findsOneWidget);
    expect(find.text('https://example.com/caterer'), findsOneWidget);
    await tester.ensureVisible(_namedInput('Signing secret'));
    expect(
      tester
          .widget<EditableText>(_namedInput('Signing secret'))
          .controller
          .text,
      isEmpty,
    );
    await tester.enterText(_namedInput('Signing secret'), 'n' * 32);
    await tester.tap(find.text('Save automation'));
    await pumpFeatureUi(tester);
    expect(forms.actions!.single['webhookSecret'], 'n' * 32);
    await close();

    await open();
    expect(find.text('Tell the caterer'), findsNothing);
    await close();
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
  Widget child, {
  MemoryCommandJournalStorage? phone,
}) async {
  await tester.binding.setSurfaceSize(const Size(430, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        if (phone != null) ...keptDraftOverrides(phone),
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
  // Typing scrolls its caret into view on the next frame, and a menu closes
  // when its page scrolls.
  await pumpFeatureUi(tester);
  final anchor = find.byWidgetPredicate(
    (widget) => widget is CatchPickerField && widget.label == field,
  );
  await ensureCentered(tester, anchor);
  await tester.tap(anchor);
  await pumpFeatureUi(tester);
  await tester.tap(find.text(value));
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
  _Crm() : super(_UnusedFunctions(), summaries: _reader());
  final pager = _DraftPager();
  int revision = 7;
  @override
  LivePager<HostCampaignSendSummary> watchDraftCampaigns(
    String organizerId, {
    int pageSize = 50,
  }) => pager;

  @override
  Future<HostCampaign> getCampaignReport(
    String organizerId,
    String campaignId,
  ) async => HostCampaign(
    organizerId: organizerId,
    campaignId: campaignId,
    status: 'draft',
    revision: revision,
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
  of: find.byWidgetPredicate((w) => w is CatchFieldInput && w.label == title),
  matching: find.byType(EditableText),
);

/// No drafts on the first page; the second page holds one.
class _DraftPager implements LivePager<HostCampaignSendSummary> {
  final _controller = StreamController<LivePages<HostCampaignSendSummary>>();
  var loadMoreCalls = 0;

  @override
  Stream<LivePages<HostCampaignSendSummary>> get pages {
    _controller.add(const LivePages(items: [], hasMore: true));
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
