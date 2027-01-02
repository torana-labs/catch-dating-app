import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_events/data/private_event_preferences_repository.dart';
import 'package:catch_forms/data/event_offer_preferences_repository.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_section.dart';
import 'package:catch_forms/domain/forms/host_response_query.dart';
import 'package:catch_host_app/forms/form_payment_sheet.dart';
import 'package:catch_host_app/forms/form_publish_review_sheet.dart';
import 'package:catch_host_app/forms/form_question_sheet.dart';
import 'package:catch_host_app/forms/form_section_sheet.dart';
import 'package:catch_host_app/forms/form_settings_logic_sheet.dart';
import 'package:catch_host_app/forms/form_settings_payment_section.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/offer_settings_section.dart';
import 'package:catch_host_app/forms/responses_query_editor.dart';
import 'package:catch_host_app/people/duplicates/widgets/merge_confirm_sheet.dart';
import 'package:catch_host_app/people/sends/sends_sheets_body.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_host_app/people/widgets/person_call_sheet.dart';
import 'package:catch_host_app/people/widgets/person_details_sheet.dart';
import 'package:catch_host_app/people/widgets/person_tags_sheet.dart';
import 'package:catch_organizers/domain/follower_update_allowance.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

import '../../people/duplicates/duplicates_fixtures.dart';
import '../../support/forms/forms_fixtures.dart';
import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';

/// The sheets of Forms and People, each over an empty page.
final hostSheetCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_sheet_form_kinds',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => const _HostSheetFrame(HostFormKindPicker()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_form_section',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(_formSection()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_form_publish',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(
      HostFormPublishReviewSheet(state: _editorState, onChoose: (_) {}),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_form_question',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(_formQuestion()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_form_rule',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(
      HostFormLogicRuleSheet(definition: _definition, onSave: (_) {}),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_form_fee',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => const _HostSheetFrame(
      HostFormFeeSheet(
        payment: null,
        connections: [],
        collectThroughCatch: true,
        collectionMode: HostFormPaymentMode.test,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_form_payment',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(_formPayment()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_form_query',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(_query()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_offer_review',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(_offerReview()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_handoff',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(_handoff()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_handoff_new',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) =>
        _HostSheetFrame(_handoff(status: HostManualSendTaskStatus.queued)),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_handoff_options',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(_handoffOptions()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_follower_update',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(
      _followerUpdate(
        const FollowerWhatsappAllowance(limit: 4, days: 30, left: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_follower_update_app_only',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(
      _followerUpdate(
        FollowerWhatsappAllowance(
          limit: 4,
          days: 30,
          left: 0,
          nextAt: DateTime(2026, 11, 12, 18, 30),
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_merge',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) =>
        _HostSheetFrame(HostMergeConfirmSheet(pair: duplicatePair('pair-1'))),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_person_details',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(
      HostPersonDetailsSheet(detail: peopleDetail(), onSave: (_) async {}),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_person_note',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => const _HostSheetFrame(
      HostPeopleTextSheet(
        title: 'Add a note',
        fieldTitle: 'Note',
        saveLabel: 'Save',
        lines: 4,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_person_tags',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(
      HostPersonTagsSheet(
        tags: const ['Regular', 'Brings friends', 'Helps set up'],
        onSave: (_) async {},
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_person_call',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(HostPersonCallSheet(onSave: (_) async {})),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_message_review',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(hostComposeReviewCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_sheet_message_refused',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _HostSheetFrame(hostComposeReviewCapture(refused: true)),
  ),
];

/// An empty page with [sheet] at its foot.
class _HostSheetFrame extends StatelessWidget {
  const _HostSheetFrame(this.sheet);

  final Widget sheet;

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: Align(alignment: Alignment.bottomCenter, child: sheet),
  );
}

final _at = DateTime(2026, 10, 27, 18);

final _definition =
    HostFormDefinition.fromMap(const {
      'schemaVersion': 1,
      'title': 'Join the Sunday run',
      'description': null,
      'purpose': 'application',
      'identityPolicy': 'phoneVerified',
      'sections': [
        {
          'sectionId': 'about',
          'title': 'About you',
          'description': null,
          'pageBreak': false,
          'questions': <Object?>[],
        },
      ],
      'logicRules': <Object?>[],
      'appearance': {
        'preset': 'minimal',
        'logoAssetId': null,
        'coverAssetId': null,
        'activityKind': null,
      },
      'availability': {
        'opensAt': null,
        'closesAt': null,
        'responseLimit': null,
        'closedMessage': null,
      },
      'consent': {
        'consentCopy': 'I agree.',
        'consentVersion': 'v1',
        'retentionCopy': 'Kept for this form.',
      },
      'completion': {
        'title': 'Thanks',
        'message': 'We will write to you.',
        'actionKind': 'none',
        'actionLabel': null,
        'actionUrl': null,
      },
    }).replaceSection(
      0,
      HostFormSection.create(sectionId: 'about', title: 'About you')
          .addQuestion(formQuestion('name', 'What should we call you?'))
          .addQuestion(
            formQuestion(
              'pace',
              'What pace do you run?',
              kind: HostFormQuestionKind.singleChoice,
              choices: ['Chatty', 'Steady', 'Brisk'],
            ),
          ),
    );

final _editorState = HostFormEditorState(
  editor: HostFormEditor(
    form: formSummary(),
    definition: _definition,
    validationIssues: const [],
  ),
);

Widget _formSection() => HostFormSectionSheet(
  title: 'About you',
  index: 1,
  count: 3,
  questionCount: 3,
  sectionId: 'about',
  onTitleChanged: (_) {},
  onMove: (_) {},
  onRemove: () {},
);

Widget _formQuestion() => HostFormQuestionSheet(
  definition: _definition,
  sectionIndex: 0,
  questionIndex: 1,
  editor: HostFormEditorController(),
  onRemoved: () {},
);

Widget _formPayment() => HostFormPaymentSheet(
  payment: HostFormPaymentRecord(
    paymentId: 'payment-1',
    status: HostFormPaymentStatus.submitted,
    mode: HostFormPaymentMode.test,
    amountPaise: 20000,
    refundedAmountPaise: 0,
    createdAt: _at,
    updatedAt: _at,
    receipt: 'cfp_1234567890abcdef',
    providerOrderId: 'order_demo123',
    responseId: 'response-1',
  ),
  onOpenResponse: () {},
  onCopy: (_) {},
);

Widget _query() => HostResponsesQueryEditor(
  fields: const [
    HostResponseQueryField(
      questionId: 'pace',
      label: 'What pace do you run?',
      kind: 'singleChoice',
      operators: {
        HostResponseOperator.choiceAny,
        HostResponseOperator.choiceNone,
      },
      sortable: false,
      options: {'chatty': 'Chatty', 'steady': 'Steady', 'brisk': 'Brisk'},
    ),
  ],
  initial: null,
  onApply: (_) {},
);

Widget _offerReview() => HostOfferSettingsReviewSheet(
  review: EventOfferPreferencesPreview(
    request: EventOfferPreferencesUpdateRequest(
      organizerId: 'org-1',
      eventId: 'event-1',
      requestId: 'request-1',
      expectedEventSourceRevision: 8,
      expectedPreferencesRevision: 0,
      reviewedDefaultsHash: List.filled(64, 'a').join(),
      intents: const PrivateEventPreferenceIntents(),
    ),
    current: null,
    candidate: const PrivateEventPreferencesSnapshot(
      revision: 1,
      intents: PrivateEventPreferenceIntents(),
      resolvedValues: {
        'expectedAmountMinor': 150000,
        'currency': 'INR',
        'offerValidityMinutes': 1440,
      },
      paymentTerms: {},
    ),
    existingOffers: const EventOffersAlreadyMade(offered: 3, drafts: 1),
  ),
  summary: '₹1,500',
);

HostManualSendTask _task({
  HostManualSendTaskStatus status = HostManualSendTaskStatus.handoffOpened,
}) => HostManualSendTask(
  organizerId: 'org-1',
  taskId: 'task-1',
  contactId: 'contact-1',
  displayName: 'Rhea Kapoor',
  status: status,
  active: true,
  revision: 1,
  phoneE164: '+919800000001',
  prefillText: 'See you on Sunday',
  openCount: 1,
  createdAt: _at,
  updatedAt: _at,
  openedAt: _at,
  expiresAt: _at.add(const Duration(days: 30)),
);

Widget _handoff({
  HostManualSendTaskStatus status = HostManualSendTaskStatus.handoffOpened,
}) => HostManualSendSheet(
  task: _task(status: status),
  onOpenWhatsapp: (task, {required stillOpen}) async => task,
  onMark: (_, _) async {},
);

Widget _handoffOptions() =>
    HostManualSendReplanSheet(tasks: [_task()], results: const {});

Widget _followerUpdate(FollowerWhatsappAllowance whatsapp) =>
    HostFollowerUpdateSheet(
      remainingQuota: 2,
      weeklyQuota: 3,
      whatsapp: whatsapp,
      requestIdFactory: () => 'request-1',
      onSubmit: ({required requestId, required text}) async => null,
      text: 'Sunday’s run starts at the lighthouse.',
    );
