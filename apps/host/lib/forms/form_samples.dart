import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_ui/catch_ui.dart';

/// Made-up records of the usual shape and length, which the form pages load as
/// grey shapes. Nobody ever reads them.
final hostFormPreviewSample = HostFormDefinition.fromMap({
  'title': CatchSkeleton.sampleRecordTitle,
  'description': CatchSkeleton.sampleDescriptionText,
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
  status: HostResponseStatus.content,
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
