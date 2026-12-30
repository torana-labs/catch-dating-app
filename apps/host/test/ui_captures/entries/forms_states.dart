// Empty, loading and failed states of the Host forms screens: each entry draws the route's own
// screen with one read still waiting, refused, or answered with nothing.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/data/host_response_query_repository.dart';
import 'package:catch_forms/data/read_models/host_form_new_response_count.dart';
import 'package:catch_forms/data/read_models/host_form_payment_reads.dart';
import 'package:catch_forms/data/read_models/host_response_status_counts.dart';
import 'package:catch_forms/domain/forms/host_form_analytics.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_export.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_forms/domain/forms/host_response_query.dart';
import 'package:catch_host_app/forms/applications_screen.dart';
import 'package:catch_host_app/forms/form_automations_screen.dart';
import 'package:catch_host_app/forms/form_new_body.dart';
import 'package:catch_host_app/forms/form_new_state.dart';
import 'package:catch_host_app/forms/form_payments_screen.dart';
import 'package:catch_host_app/forms/form_questions_screen.dart';
import 'package:catch_host_app/forms/form_screen.dart';
import 'package:catch_host_app/forms/form_settings_screen.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/host_response_review_detail.dart';
import 'package:catch_host_app/forms/offer_screen.dart';
import 'package:catch_host_app/forms/response_screen.dart';
import 'package:catch_host_app/forms/responses_screen.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/people/host_audience_view.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/forms/forms_fixtures.dart';
import '../../support/people/people_fixtures.dart';

final _failure = StateError('The read was refused');
const _uid = 'capture-manager';
const _organizerId = 'lantern-lane';
const _formId = 'join-the-run';
Future<T> _waiting<T>() => Completer<T>().future;
Future<T> _refused<T>() => Future.error(_failure);

List<Object> _account() => [
  ...hostShellCaptureOverrides(_uid),
  uidProvider.overrideWithValue(const AsyncData<String?>(_uid)),
  firebaseAuthProvider.overrideWithValue(
    MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: _uid)),
  ),
];

// ---- The Forms tab --------------------------------------------------------

class _Directory extends HostFormsDirectoryController {
  _Directory(this._read);
  final Future<HostFormsDirectoryState> Function(HostFormListRequest) _read;

  @override
  Future<HostFormsDirectoryState> build(HostFormListRequest request) =>
      _read(request);
}

List<Object> _formsTab(
  Future<HostFormsDirectoryState> Function(HostFormListRequest) read,
) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  for (final id in [null, peopleOrganizer.id])
    hostPeopleOrganizerProvider(id).overrideWithValue(peopleOrganizerScope),
  hostFormsDirectoryControllerProvider.overrideWith2((_) => _Directory(read)),
  hostFormNewResponseCountProvider.overrideWith((_, _) async => 2),
];

HostPeopleScreen _formsTabScreen() =>
    HostPeopleScreen(now: peopleNow, view: HostAudienceView.forms);

Future<HostFormsDirectoryState> _noForms(HostFormListRequest _) async =>
    const HostFormsDirectoryState(forms: [], hasMore: false);

/// Every form, and none for a search.
Future<HostFormsDirectoryState> _searchedForms(
  HostFormListRequest request,
) async => HostFormsDirectoryState(
  forms: request.query == null ? formsList : const [],
  hasMore: false,
);

Future<HostFormsDirectoryState> _secondPageFailed(
  HostFormListRequest _,
) async => HostFormsDirectoryState(
  forms: formsList,
  hasMore: true,
  loadMoreError: _failure,
);

// ---- One form -------------------------------------------------------------

class _Editor extends HostFormEditorController {
  _Editor(this._read, this._events);
  final Future<HostFormEditorState> Function() _read;
  final Future<HostOfferEventTargetPage> Function() _events;

  @override
  bool editorBoundTo(String? accountId) => true;

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) =>
      _read();

  @override
  Future<HostOfferEventTargetPage> listTargetEvents({String? cursor}) =>
      _events();
}

HostFormEditorState _formOf({
  HostFormLifecycleStatus status = HostFormLifecycleStatus.published,
  int responses = 61,
  Set<HostFormAutomationActionKind> actions = const {
    HostFormAutomationActionKind.createCrmContact,
  },
  List<Object?> sections = const [_aboutYou, _noQuestions],
}) => HostFormEditorState(
  editor: HostFormEditor(
    form: formSummary(status: status, responses: responses, actions: actions),
    definition: HostFormDefinition.fromMap({
      'schemaVersion': 1,
      'title': 'Join the Sunday run',
      'description': null,
      'purpose': 'application',
      'identityPolicy': 'phoneVerified',
      'defaultTargetKind': 'organizer',
      'defaultTargetId': null,
      'sections': sections,
      'logicRules': const <Object?>[],
      'appearance': const {'preset': 'minimal'},
      'availability': const <String, Object?>{},
      'consent': const {
        'consentCopy': 'I consent.',
        'consentVersion': 'v1',
        'retentionCopy': 'Kept for this run.',
      },
      'completion': const {'title': 'Thanks', 'actionKind': 'none'},
    }),
    validationIssues: const [],
  ),
);

const _aboutYou = <String, Object?>{
  'sectionId': 'about',
  'title': 'About you',
  'description': null,
  'pageBreak': false,
  'questions': [
    {
      'questionId': 'pace',
      'key': 'pace',
      'label': 'Your easy pace',
      'helpText': null,
      'kind': 'shortText',
      'required': true,
      'options': <Object?>[],
      'canonicalFieldId': null,
      'privacyClass': 'organizerCustom',
      'prefillPolicy': 'never',
      'hostPresentation': 'detailOnly',
      'validation': <String, Object?>{},
    },
  ],
};

const _noQuestions = <String, Object?>{
  'sectionId': 'before',
  'title': 'Before you come',
  'description': null,
  'pageBreak': false,
  'questions': <Object?>[],
};

/// A form just made: nothing asked, nothing sent, nothing happens after.
HostFormEditorState _newForm() => _formOf(
  status: HostFormLifecycleStatus.draft,
  responses: 0,
  actions: const {},
  sections: const [],
);

class _Answers extends HostFormResponsesController {
  _Answers(this._read);
  final Future<HostFormResponsesState> Function(HostFormResponseListRequest)
  _read;

  @override
  Future<HostFormResponsesState> build(HostFormResponseListRequest request) =>
      _read(request);
}

Future<HostFormResponsesState> _noAnswers(
  HostFormResponseListRequest _,
) async =>
    const HostFormResponsesState(responses: [], entries: [], nextCursor: null);

class _FormPayment extends HostFormPaymentController {
  @override
  Future<HostFormPaymentSetupState> build(String organizerId) async =>
      const HostFormPaymentSetupState(
        setup: HostFormPaymentSetup(available: false, connections: []),
      );
}

List<Object> _form(
  Future<HostFormEditorState> Function() read, {
  Future<HostFormResponsesState> Function(HostFormResponseListRequest)? answers,
  AsyncValue<HostFormAnalytics> analytics = const AsyncData(formAnalytics),
  Future<HostOfferEventTargetPage> Function()? events,
}) => [
  ..._account(),
  hostFormEditorControllerProvider(
    _organizerId,
    _formId,
  ).overrideWith(() => _Editor(read, events ?? _waiting)),
  hostFormResponsesControllerProvider.overrideWith2(
    (_) => _Answers(answers ?? _noAnswers),
  ),
  hostFormAnalyticsProvider(
    organizerId: _organizerId,
    formId: _formId,
    versionId: 'version-$_formId',
  ).overrideWithValue(analytics),
  hostResponseStatusCountsProvider(
    organizerId: _organizerId,
    formId: _formId,
  ).overrideWithValue(const AsyncData(null)),
  hostFormPaymentControllerProvider(
    _organizerId,
  ).overrideWith(_FormPayment.new),
];

HostFormScreen _formScreen() =>
    HostFormScreen(organizerId: _organizerId, formId: _formId, now: formsNow);

HostFormQuestionsScreen _questionsScreen() =>
    const HostFormQuestionsScreen(organizerId: _organizerId, formId: _formId);

HostFormSettingsScreen _settingsScreen() =>
    const HostFormSettingsScreen(organizerId: _organizerId, formId: _formId);

HostResponsesScreen _responsesScreen([
  HostResponsesView view = HostResponsesView.responses,
]) => HostResponsesScreen(
  organizerId: _organizerId,
  formId: _formId,
  now: formsNow,
  initialView: view,
);

HostApplicationsScreen _applicationsScreen() =>
    HostApplicationsScreen(organizerId: _organizerId, now: formsNow);

/// Results of a form somebody answered, with one question still too quiet to
/// show.
HostFormAnalytics _results({required bool answered}) => HostFormAnalytics(
  formId: _formId,
  versionId: 'version-$_formId',
  version: 1,
  opens: 0,
  starts: 0,
  submissions: 0,
  withdrawals: 0,
  completionRate: 0,
  medianCompletionMillis: 0,
  questions: [
    if (answered) ...formAnalytics.questions,
    HostFormQuestionAggregate(
      questionId: 'distance',
      label: 'How far do you usually go?',
      kind: 'singleChoice',
      privacyClass: 'organizerCustom',
      responseCount: answered ? 2 : 0,
      choiceCounts: const [],
      numericCount: 0,
      numericSum: 0,
      numericMin: null,
      numericMax: null,
    ),
  ],
  sources: const [],
  privacyThreshold: 5,
);

/// Opens the events to use the form for.
Future<void> _chooseEvent(WidgetTester tester) async {
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUi(tester);
  final choose = find.byKey(
    const ValueKey<String>('host-form-target-choose-event'),
  );
  await ensureCentered(tester, choose);
  await tester.tap(choose);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
}

// ---- Answers searched by question -----------------------------------------

class _QueryGateway implements HostResponseQueryGateway {
  const _QueryGateway(this.read);
  final Future<HostResponseQueryPage> Function() read;

  @override
  Future<HostResponseQueryPage> query(HostResponseQueryRequest request) =>
      read();
}

/// No download was left unfinished.
class _NoExports extends Fake implements HostResponseExportGateway {
  @override
  Future<HostResponseExportCommand?> pending({
    required String accountId,
    required String organizerId,
    required String formId,
  }) async => null;
}

List<Object> _query(Future<HostResponseQueryPage> Function() read) => [
  ..._form(() async => _formOf()),
  hostResponseQueryGatewayProvider.overrideWithValue(_QueryGateway(read)),
  hostResponseExportGatewayProvider.overrideWithValue(_NoExports()),
];

Future<HostResponseQueryPage> _nobodyAnswered() async =>
    const HostResponseQueryPage(
      form: HostResponseQueryForm(
        formId: _formId,
        title: 'Join the Sunday run',
        versionId: 'version-$_formId',
        version: 1,
      ),
      items: [],
      nextCursor: null,
      total: 0,
      selectedIds: {},
      queryHash: 'query',
      resultHash: 'result',
      fieldCatalog: [
        HostResponseQueryField(
          questionId: 'runs',
          label: 'Runs a week',
          kind: 'number',
          operators: {HostResponseOperator.numberGte},
          sortable: true,
          options: {},
        ),
      ],
    );

Future<void> _openQuery(WidgetTester tester) async {
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUi(tester);
  await tester.tap(find.byKey(const ValueKey<String>('host-responses-query')));
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
}

/// Asks for people who run a lot, which nobody answered.
Future<void> _openQueryWithFilter(WidgetTester tester) async {
  await _openQuery(tester);
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  await tester.tap(find.byKey(const ValueKey('response-query-filter')));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  final add = find.byKey(const ValueKey('response-add-condition-'));
  await tester.ensureVisible(add);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  await tester.tap(add);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  final value = find.byKey(const ValueKey('response-value-0-null-null'));
  await tester.ensureVisible(value);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  await tester.enterText(value, '30');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  await tester.tap(find.byKey(const ValueKey('response-query-apply')));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
}

// ---- Automations ----------------------------------------------------------

class _Rules extends HostFormAutomationsController {
  _Rules(this._state);
  final HostFormAutomationsState _state;

  @override
  Future<HostFormAutomationsState> build(
    String organizerId,
    String? formId,
  ) async => _state;
}

class _Drafts extends HostAutomationMessagesController {
  _Drafts(this._read);
  final Stream<HostAutomationMessagesState> Function() _read;

  @override
  Stream<HostAutomationMessagesState> build(String organizerId) => _read();
}

HostFormAutomationRule _rule(HostFormAutomationTrigger trigger) =>
    HostFormAutomationRule(
      ruleId: 'rule',
      organizerId: _organizerId,
      formId: null,
      name: 'Welcome new runners',
      enabled: true,
      revision: 1,
      trigger: trigger,
      condition: null,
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
      updatedAt: DateTime(2026, 11, 2),
    );

final _runs = [
  for (var run = 0; run < 3; run++)
    HostFormAutomationRun(
      runId: 'run-$run',
      ruleId: 'rule',
      ruleRevision: 1,
      responseId: null,
      eventKind: 'applicationAccepted',
      status: HostFormAutomationRunStatus.succeeded,
      attemptCount: 1,
      actionResults: const [],
      errorMessage: null,
      createdAt: formsNow.subtract(Duration(days: run + 1)),
      completedAt: formsNow.subtract(Duration(days: run + 1)),
    ),
];

List<Object> _automations(
  HostFormAutomationsState state, {
  Future<HostSavedAudienceFilterOptions> Function()? options,
  Stream<HostAutomationMessagesState> Function()? drafts,
}) => [
  ..._account(),
  hostFormAutomationsControllerProvider.overrideWith2((_) => _Rules(state)),
  hostSavedAudienceFilterOptionsProvider(_organizerId).overrideWith(
    (_) =>
        options?.call() ??
        Future.value(const HostSavedAudienceFilterOptions.empty()),
  ),
  hostAutomationMessagesControllerProvider(_organizerId).overrideWith(
    () => _Drafts(
      drafts ??
          () => Stream.value(const HostAutomationMessagesState(messages: [])),
    ),
  ),
];

HostFormAutomationsState _oneRule(HostFormAutomationTrigger trigger) =>
    HostFormAutomationsState(
      rules: [_rule(trigger)],
      runs: const [],
      hasMore: false,
    );

HostFormAutomationsScreen _automationsScreen() =>
    const HostFormAutomationsScreen(organizerId: _organizerId);

/// Opens the rule, at the part that says what it needs.
Future<void> _openRule(WidgetTester tester, [String? part]) async {
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUi(tester);
  await tester.tap(find.byKey(const ValueKey<String>('automation-edit-rule')));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
  if (part != null) {
    await ensureCentered(tester, find.byKey(ValueKey<String>(part)));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
  }
}

// ---- Payments -------------------------------------------------------------

class _Payments extends Fake implements HostFormPaymentReads {
  _Payments(this._read);
  final Stream<LivePages<HostFormPaymentRecord>> Function() _read;

  @override
  LivePager<HostFormPaymentRecord> watchPages({
    required String organizerId,
    required String formId,
    HostFormPaymentFilter filter = HostFormPaymentFilter.all,
    int pageSize = 50,
  }) => _PaymentPages(_read);
}

class _PaymentPages implements LivePager<HostFormPaymentRecord> {
  _PaymentPages(this._read);
  final Stream<LivePages<HostFormPaymentRecord>> Function() _read;

  @override
  Stream<LivePages<HostFormPaymentRecord>> get pages => _read();

  @override
  void loadMore() {}
}

List<Object> _payments(
  Stream<LivePages<HostFormPaymentRecord>> Function() read,
) => [
  ..._form(() async => _formOf()),
  hostFormPaymentReadsProvider.overrideWithValue(_Payments(read)),
];

HostFormPaymentsScreen _paymentsScreen() =>
    const HostFormPaymentsScreen(organizerId: _organizerId, formId: _formId);

// ---- One answer and an offer ----------------------------------------------

List<Object> _offerAccount(AsyncValue<String?> uid) => [
  ...hostShellCaptureOverrides(_uid),
  uidProvider.overrideWithValue(uid),
  firebaseAuthProvider.overrideWithValue(
    MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: _uid)),
  ),
];

HostOfferScreen _offerScreen() => const HostOfferScreen(
  organizerId: _organizerId,
  responseId: 'response-tara',
  recipientLabel: 'Tara Menon',
);

final formsStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_forms_empty',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formsTab(_noForms),
    builder: (context) => _formsTabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_forms_loading',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formsTab((_) => _waiting()),
    builder: (context) => _formsTabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_forms_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formsTab((_) => _refused()),
    builder: (context) => _formsTabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_forms_more_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formsTab(_secondPageFailed),
    builder: (context) => _formsTabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_forms_search_no_match',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formsTab(_searchedForms),
    drive: (tester) async {
      await tester.runAsync(flushTestEventQueue);
      await pumpFeatureUi(tester);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey<String>('host-forms-search')),
          matching: find.byType(EditableText),
        ),
        'chess',
      );
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    },
    builder: (context) => _formsTabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_applications_empty',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_waiting),
    builder: (context) => _applicationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_applications_loading',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_waiting, answers: (_) => _waiting()),
    builder: (context) => _applicationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_applications_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_waiting, answers: (_) => _refused()),
    builder: (context) => _applicationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_responses_empty',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _formOf(responses: 0)),
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_responses_no_match',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _formOf()),
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_responses_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _formOf(), answers: (_) => _waiting()),
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_responses_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _formOf(), answers: (_) => _refused()),
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_responses_form_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_refused),
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_results_empty',
    routeIds: const <String>['hostFormAnalyticsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(
      () async => _formOf(responses: 0),
      analytics: AsyncData(_results(answered: false)),
    ),
    builder: (context) => _responsesScreen(HostResponsesView.results),
  ),
  ScreenCaptureEntry(
    id: 'host_form_results_quiet_question',
    routeIds: const <String>['hostFormAnalyticsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(
      () async => _formOf(),
      analytics: AsyncData(_results(answered: true)),
    ),
    builder: (context) => _responsesScreen(HostResponsesView.results),
  ),
  ScreenCaptureEntry(
    id: 'host_form_results_loading',
    routeIds: const <String>['hostFormAnalyticsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(
      () async => _formOf(),
      analytics: const AsyncLoading(),
    ),
    builder: (context) => _responsesScreen(HostResponsesView.results),
  ),
  ScreenCaptureEntry(
    id: 'host_form_results_error',
    routeIds: const <String>['hostFormAnalyticsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(
      () async => _formOf(),
      analytics: AsyncError(_failure, StackTrace.empty),
    ),
    builder: (context) => _responsesScreen(HostResponsesView.results),
  ),
  ScreenCaptureEntry(
    id: 'host_response_query_empty',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _query(_nobodyAnswered),
    drive: _openQuery,
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_response_query_no_match',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _query(_nobodyAnswered),
    drive: _openQueryWithFilter,
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_response_query_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _query(_waiting),
    drive: _openQuery,
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_response_query_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _query(_refused),
    drive: _openQuery,
    builder: (context) => _responsesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_nothing_yet',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _newForm()),
    builder: (context) => _formScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_parts_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(
      () async => _formOf(),
      answers: (_) => _waiting(),
      analytics: const AsyncLoading(),
    ),
    builder: (context) => _formScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_parts_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(
      () async => _formOf(),
      answers: (_) => _refused(),
      analytics: AsyncError(_failure, StackTrace.empty),
    ),
    builder: (context) => _formScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_questions_empty',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _newForm()),
    builder: (context) => _questionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_questions_empty_section',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _formOf()),
    builder: (context) => _questionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_questions_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_waiting),
    builder: (context) => _questionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_questions_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_refused),
    builder: (context) => _questionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_new_error',
    routeIds: const <String>['hostFormTemplatesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (context) => CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: context.l10n.hostFormsNewTitle,
          back: CatchTopBarBack(
            label: context.l10n.hostFormsClose,
            close: true,
            onPressed: () {},
          ),
        ),
        body: HostFormNewBody(
          state: const HostFormNewState(),
          onChoose: (_) {},
          onTemplates: () {},
          onRetry: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_form_settings_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_waiting),
    builder: (context) => _settingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_settings_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(_refused),
    builder: (context) => _settingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_settings_events_empty',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(
      () async => _formOf(),
      events: () async => const HostOfferEventTargetPage([], null),
    ),
    drive: _chooseEvent,
    builder: (context) => _settingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_settings_events_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _formOf()),
    drive: _chooseEvent,
    builder: (context) => _settingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_settings_events_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => _formOf(), events: _refused),
    drive: _chooseEvent,
    builder: (context) => _settingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_audience_automations_more_error',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      HostFormAutomationsState(
        rules: [_rule(HostFormAutomationTrigger.applicationAccepted)],
        runs: _runs,
        hasMore: true,
        runsError: _failure,
      ),
    ),
    builder: (context) => _automationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_automation_editor_no_form',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      _oneRule(HostFormAutomationTrigger.responseSubmitted),
    ),
    drive: (tester) => _openRule(tester, 'automation-no-form'),
    builder: (context) => _automationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_automation_editor_loading',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      _oneRule(HostFormAutomationTrigger.applicationAccepted),
      options: _waiting,
    ),
    drive: _openRule,
    builder: (context) => _automationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_automation_editor_error',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      _oneRule(HostFormAutomationTrigger.applicationAccepted),
      options: _refused,
    ),
    drive: _openRule,
    builder: (context) => _automationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_automation_editor_no_drafts',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      _oneRule(HostFormAutomationTrigger.applicationAccepted),
    ),
    drive: (tester) => _openRule(tester, 'automation-drafts-empty'),
    builder: (context) => _automationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_automation_editor_drafts_loading',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      _oneRule(HostFormAutomationTrigger.applicationAccepted),
      drafts: () => Stream.fromFuture(_waiting()),
    ),
    drive: (tester) => _openRule(tester, 'automation-add-action'),
    builder: (context) => _automationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_automation_editor_drafts_error',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      _oneRule(HostFormAutomationTrigger.applicationAccepted),
      drafts: () => Stream.error(_failure),
    ),
    drive: (tester) => _openRule(tester, 'automation-drafts-failed'),
    builder: (context) => _automationsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_payments_empty',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _payments(
      () => Stream.value(const LivePages(items: [], hasMore: false)),
    ),
    builder: (context) => _paymentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_payments_no_match',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _payments(
      () => Stream.value(const LivePages(items: [], hasMore: false)),
    ),
    drive: (tester) async {
      await tester.runAsync(flushTestEventQueue);
      await pumpFeatureUi(tester);
      final refunds = find.descendant(
        of: find.byKey(const ValueKey<String>('host-form-payments-filter')),
        matching: find.text('Refunds'),
      );
      await tester.ensureVisible(refunds);
      await pumpFeatureUi(tester);
      await tester.tap(refunds);
      await pumpFeatureUi(tester);
    },
    builder: (context) => _paymentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_payments_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _payments(() => Stream.fromFuture(_waiting())),
    builder: (context) => _paymentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_payments_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _payments(() => Stream.error(_failure)),
    builder: (context) => _paymentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_response_blank',
    routeIds: const <String>['hostFormResponseDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._account(),
      hostResponseReviewDetailProvider((
        organizerId: _organizerId,
        responseId: 'response-tara',
        applicationId: null,
      )).overrideWithValue(
        AsyncData(
          HostResponseReviewDetail(
            response: HostFormResponseDetail(
              response: formEntries.first.response!,
              answers: const [
                HostFormResponseAnswer(
                  questionId: 'pace',
                  key: 'pace',
                  label: 'Your easy pace',
                  kind: 'shortText',
                  privacyClass: 'organizer',
                  hostPresentation: 'answer',
                  answer: null,
                  origin: HostFormDataOrigin.respondentGranted,
                  assetDownloads: [],
                ),
              ],
              consentVersion: 'v1',
              completionMillis: 4000,
            ),
          ),
        ),
      ),
    ],
    builder: (context) => const HostResponseScreen(
      organizerId: _organizerId,
      responseId: 'response-tara',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_account_loading',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerAccount(const AsyncLoading()),
    builder: (context) => _offerScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_account_error',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerAccount(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => _offerScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_account_switching',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerAccount(const AsyncData('another-manager')),
    builder: (context) => _offerScreen(),
  ),
];
