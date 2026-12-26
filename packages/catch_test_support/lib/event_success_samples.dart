import 'package:catch_formats/domain/event_success_coach.dart';
import 'package:catch_formats/domain/event_success_models.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';

/// Event figures for tests and the gallery: a good night, one that needed more
/// structure, and one with a safety report.
abstract final class SampleEventScorecards {
  static const strongSocialRun = EventSuccessScorecard(
    bookedCount: 28,
    checkedInCount: 25,
    attendeesWhoMetTwoPlusPeople: 19,
    mutualMatchCount: 4,
    chatStartedCount: 3,
    averageWelcomeRating: 4.4,
    averageStructureRating: 4.1,
    safetyIncidentCount: 0,
    catchSentCount: 14,
    attendeesWhoCaughtSomeone: 11,
    catchRecipientCount: 12,
    catchRate: 0.44,
    feedbackResponseCount: 12,
    assignmentParticipantCount: 23,
    assignmentOptOutCount: 2,
    wingmanRequestCount: 1,
  );

  static const needsStructure = EventSuccessScorecard(
    bookedCount: 34,
    checkedInCount: 23,
    attendeesWhoMetTwoPlusPeople: 9,
    mutualMatchCount: 1,
    chatStartedCount: 0,
    averageWelcomeRating: 3.6,
    averageStructureRating: 3.1,
    safetyIncidentCount: 0,
    catchSentCount: 5,
    attendeesWhoCaughtSomeone: 4,
    catchRecipientCount: 5,
    catchRate: 0.174,
    feedbackResponseCount: 4,
    assignmentParticipantCount: 10,
    assignmentOptOutCount: 8,
    wingmanRequestCount: 3,
  );

  static const safetyReviewRequired = EventSuccessScorecard(
    bookedCount: 30,
    checkedInCount: 27,
    attendeesWhoMetTwoPlusPeople: 20,
    mutualMatchCount: 4,
    chatStartedCount: 4,
    averageWelcomeRating: 4.0,
    averageStructureRating: 4.0,
    safetyIncidentCount: 1,
    catchSentCount: 10,
    attendeesWhoCaughtSomeone: 9,
    catchRecipientCount: 10,
    catchRate: 0.333,
    feedbackResponseCount: 10,
    assignmentParticipantCount: 24,
    assignmentOptOutCount: 1,
  );
}

/// The coach's advice after the night that needed more structure.
final samplePostEventBrief = const EventSuccessCoach().analyze(
  playbook: EventSuccessPlaybookLibrary.socialRun,
  scorecard: SampleEventScorecards.needsStructure,
);
