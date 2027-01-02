import 'package:catch_forms/domain/forms/host_form_analytics.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_forms/domain/forms/host_response_query.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/form_state.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_form_payments_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_ui/catch_ui.dart';

/// Made-up records of the usual shape and length, which the form pages load as
/// grey shapes. Nobody ever reads them.
final hostFormPreviewSample = HostFormDefinition.fromMap({
  'title': CatchSkeleton.sampleRecordTitle,
  'description': CatchSkeleton.sampleDescriptionText,
  'purpose': 'application',
  'identityPolicy': 'phoneVerified',
  'defaultTargetKind': 'organizer',
  'availability': const <String, Object?>{},
  'consent': const {
    'consentCopy': CatchSkeleton.sampleDescriptionText,
    'consentVersion': CatchSkeleton.sampleMetadataText,
    'retentionCopy': CatchSkeleton.sampleDescriptionText,
  },
  'completion': const {
    'title': CatchSkeleton.sampleRecordTitle,
    'message': CatchSkeleton.sampleDescriptionText,
    'actionKind': 'none',
  },
  'appearance': const {'preset': 'minimal', 'activityKind': null},
  'logicRules': const <Object?>[],
  'sections': [
    {
      'sectionId': 'sample',
      'title': CatchSkeleton.sampleRecordTitle,
      'questions': [
        for (final kind in [
          HostFormQuestionKind.shortText,
          HostFormQuestionKind.singleChoice,
          HostFormQuestionKind.longText,
        ])
          HostFormQuestion.create(
            questionId: 'sample_${kind.name}',
            kind: kind,
          ).toJson(),
      ],
    },
  ],
});

final hostFormEditorSample = HostFormEditorState(
  editor: HostFormEditor(
    form: _formSample(0),
    definition: hostFormPreviewSample,
    validationIssues: const [],
  ),
);

final hostFormAutomationsSample = HostFormAutomationsState(
  rules: [
    for (var rule = 0; rule < 2; rule += 1)
      HostFormAutomationRule(
        ruleId: 'sample-$rule',
        organizerId: 'sample',
        formId: null,
        name: CatchSkeleton.sampleRecordTitle,
        enabled: true,
        revision: 0,
        trigger: HostFormAutomationTrigger.responseSubmitted,
        condition: null,
        actions: const [],
        updatedAt: DateTime(2026),
      ),
  ],
  runs: const [],
  hasMore: false,
);

final hostResponseSample = HostResponseState(
  name: CatchSkeleton.samplePersonName,
  facts: const [CatchSkeleton.sampleMetadataText],
  showNote: true,
  answers: [
    for (var answer = 0; answer < 4; answer += 1)
      const HostResponseAnswer(
        question: CatchSkeleton.sampleRecordTitle,
        answer: CatchSkeleton.sampleDescriptionText,
      ),
  ],
);

final hostOfferEventsSample = [
  for (var event = 0; event < 3; event += 1)
    HostOfferEvent(
      id: 'sample-$event',
      name: CatchSkeleton.sampleRecordTitle,
      startsAt: DateTime(2026),
    ),
];

HostFormSummary _formSample(int form) => HostFormSummary(
  organizerId: 'sample',
  formId: 'sample-$form',
  title: CatchSkeleton.sampleRecordTitle,
  description: null,
  purpose: HostFormPurpose.application,
  status: HostFormLifecycleStatus.published,
  templateId: null,
  publicFormId: 'sample',
  defaultTargetKind: HostFormTargetKind.organizer,
  defaultTargetId: null,
  activeVersionId: 'sample',
  draftRevision: 1,
  publishedVersion: 1,
  submittedResponseCount: 10,
  consequences: const HostFormConsequences(
    coverage: HostFormConsequenceCoverage.exact,
    identityPolicy: null,
    enabledAutomationActionKinds: {
      HostFormAutomationActionKind.createCrmContact,
    },
  ),
  updatedAt: DateTime(2026),
  publishedAt: null,
  lastResponseAt: null,
);

final hostFormPaymentsSample = HostFormPaymentsState(
  items: [
    for (var payment = 0; payment < 3; payment += 1)
      HostFormPaymentRecord(
        paymentId: 'sample-$payment',
        status: HostFormPaymentStatus.submitted,
        mode: HostFormPaymentMode.live,
        amountPaise: 49900,
        refundedAmountPaise: 0,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        receipt: 'sample',
      ),
  ],
  hasMore: false,
);

final hostFormsSample = [
  for (var form = 0; form < 3; form += 1) _formSample(form),
];

final hostFormEntriesSample = [
  for (var entry = 0; entry < 3; entry += 1)
    HostFormInboxEntry(
      entryId: 'sample-$entry',
      submittedAt: DateTime(2026),
      application: HostApplicationSummary(
        applicationId: 'sample-$entry',
        formId: 'sample',
        formVersionId: 'sample',
        targetKind: 'organizer',
        targetId: 'sample',
        applicantDisplayName: CatchSkeleton.samplePersonName,
        reviewStatus: HostApplicationReviewStatus.submitted,
        sourceKind: HostApplicationSourceKind.native,
        providerId: null,
        submittedAt: DateTime(2026),
        revision: 0,
      ),
    ),
];

final hostFormSample = HostFormState(
  form: _formSample(0),
  waiting: hostFormEntriesSample,
);

final hostFormResultsSample = [
  for (var question = 0; question < 2; question += 1)
    HostFormQuestionAggregate(
      questionId: 'sample-$question',
      label: CatchSkeleton.sampleRecordTitle,
      kind: HostFormQuestionKind.singleChoice.name,
      privacyClass: 'standard',
      responseCount: 10,
      choiceCounts: [
        for (var choice = 0; choice < 3; choice += 1)
          HostFormChoiceCount(
            value: '$choice',
            label: CatchSkeleton.sampleMetadataText,
            count: 10,
          ),
      ],
      numericCount: 0,
      numericSum: 0,
      numericMin: null,
      numericMax: null,
    ),
];

final hostResponseQuerySample = [
  for (var row = 0; row < 3; row += 1)
    HostResponseQueryRow(
      responseId: 'sample-$row',
      formId: 'sample',
      formTitle: CatchSkeleton.sampleRecordTitle,
      versionId: 'sample',
      version: 1,
      status: HostFormResponseStatus.submitted,
      identityKind: HostFormResponseIdentityKind.phoneVerified,
      identity: const HostFormResponseIdentity(
        displayName: CatchSkeleton.samplePersonName,
        email: null,
        phoneE164: null,
        origin: HostFormDataOrigin.respondentGranted,
      ),
      sourceLinkId: null,
      submittedAt: DateTime(2026),
      withdrawnAt: null,
    ),
];
