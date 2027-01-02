import 'package:catch_live/domain/event_success_assignment_features.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Where grouping is: still reading, ready, or unable to read the rules.
enum HostFormatsRulesStatus { loading, ready, error }

/// One saved rule with the question it reads and how many agreed.
@immutable
class HostFormatsRule {
  const HostFormatsRule({
    required this.rule,
    required this.question,
    required this.formTitle,
    this.coverage,
    this.typedAnswers,
  });

  final EventSuccessAssignmentFeatureRule rule;
  final String question;
  final String formTitle;
  final EventSuccessAssignmentFeatureCoverage? coverage;

  /// What guests' typed answers were sorted into. Null when this host may not
  /// read guests' answers.
  final List<EventSuccessTypedAnswerGroup>? typedAnswers;
}

/// Everything grouping shows, as plain values.
@immutable
class HostFormatsRulesState {
  const HostFormatsRulesState({
    required this.status,
    this.rules = const <HostFormatsRule>[],
    this.sources = const <EventSuccessAssignmentFeatureSource>[],
    this.rosterCount = 0,
    this.revision = 0,
    this.error,
  });

  const HostFormatsRulesState.loading()
    : this(status: HostFormatsRulesStatus.loading);

  /// What the page's outlines are drawn from while it loads.
  static final sample = HostFormatsRulesState(
    status: HostFormatsRulesStatus.ready,
    rules: [
      for (var index = 1; index <= 3; index++)
        HostFormatsRule(
          rule: EventSuccessAssignmentFeatureRule(
            featureId: 'loading-$index',
            formId: '',
            versionId: '',
            questionId: '',
            kind: 'singleChoice',
            mode: 'spread',
            weight: 1,
          ),
          question: CatchSkeleton.sampleRecordTitle,
          formTitle: CatchSkeleton.sampleMetadataText,
        ),
    ],
  );

  final HostFormatsRulesStatus status;
  final List<HostFormatsRule> rules;

  /// The published booking-form questions a rule can use.
  final List<EventSuccessAssignmentFeatureSource> sources;

  /// Everyone on the event's roster now.
  final int rosterCount;

  /// The plan's rule revision, the fence for saving.
  final int revision;
  final Object? error;

  /// A question can become a rule: one with choices or a number.
  bool get canAdd => sources.any(
    (source) => source.questions.any(
      (q) => const {'singleChoice', 'multiChoice', 'number'}.contains(q.kind),
    ),
  );
}
