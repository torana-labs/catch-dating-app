// GENERATED CODE - DO NOT EDIT.
// Source: copy/structured_domain_copy_en.json and tool/copy/templates/structured_domain_copy/coach.dart.template

import 'package:catch_formats/domain/event_success_models.dart';

class EventSuccessCoach {
  const EventSuccessCoach();

  EventSuccessBrief analyze({
    required EventSuccessPlaybook playbook,
    required EventSuccessScorecard scorecard,
  }) {
    final recommendations = <EventSuccessRecommendation>[];
    final strengths = <String>[];

    if (scorecard.safetyIncidentCount > 0) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'safety_first',
          title: 'Look into safety before your next event',
          rationale:
              'Something was reported about safety. Find out what happened, and decide what you’ll do if it happens again.',
          priority: EventRecommendationPriority.critical,
          stage: EventSuccessStage.before,
          moduleIds: ['safety_controls', 'host_analytics'],
        ),
      );
    }

    if (scorecard.checkInRate < 0.85) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'tighten_check_in',
          title: 'Check more people in at the door',
          rationale:
              'Too few guests were checked in, so your groups, reviews and this report miss people.',
          priority: EventRecommendationPriority.high,
          stage: EventSuccessStage.arrival,
          moduleIds: ['qr_check_in'],
        ),
      );
    } else {
      strengths.add(
        'Most guests were checked in, so you can rely on this report.',
      );
    }

    if (scorecard.funnel.pendingRequestCount > 0) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'clear_request_backlog',
          title: 'Answer everyone who asked to join',
          rationale:
              'Some people are still waiting. They lose interest when they hear back late.',
          priority: EventRecommendationPriority.high,
          stage: EventSuccessStage.before,
          moduleIds: ['host_analytics'],
        ),
      );
    }

    if (scorecard.funnel.waitlistOfferCount > 0 &&
        scorecard.funnel.waitlistOfferAcceptanceRate < 0.5) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'tighten_waitlist_offer_timing',
          title: 'Make it easier to take a place from the waitlist',
          rationale:
              'Fewer than half of the places you offered were taken. Say when to arrive, and give people less time to answer.',
          priority: EventRecommendationPriority.medium,
          stage: EventSuccessStage.before,
          moduleIds: ['host_analytics'],
        ),
      );
    }

    if (scorecard.funnel.repeatAttendeeRate >= 0.25) {
      strengths.add('At least 1 in 4 guests came back.');
    }

    if (scorecard.introCoverageRate < 0.7) {
      recommendations.add(
        EventSuccessRecommendation(
          id: 'increase_intro_coverage',
          title: 'Help more people meet during the event',
          rationale: playbook.activityType.isMovementHeavy
              ? 'When people are moving, small groups and a chat at the end work better than things to do on the phone.'
              : 'Teams, changing partners or a question to ask make it easier to talk to someone new.',
          priority: EventRecommendationPriority.high,
          stage: EventSuccessStage.mixing,
          moduleIds: const ['micro_pods', 'social_missions'],
        ),
      );
    } else {
      strengths.add('Most guests met at least two new people.');
    }

    if (scorecard.assignmentCoverageRate >= 0.8) {
      strengths.add('Most guests had a group or a partner.');
    } else if (scorecard.assignmentParticipantCount > 0 &&
        scorecard.checkedInCount >= 4) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'refresh_assignment_coverage',
          title: 'Make the groups again once people have arrived',
          rationale:
              'Many guests had no group or partner, so they may have missed what you planned.',
          priority: EventRecommendationPriority.high,
          stage: EventSuccessStage.activity,
          moduleIds: ['micro_pods', 'guided_rotations'],
        ),
      );
    }

    if (scorecard.assignmentOptOutRate >= 0.25) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'reduce_assignment_pressure',
          title: 'Make it easier to join in',
          rationale:
              'At least 1 in 4 guests chose not to be put in a group or a pair. Say what will happen, or keep the rounds shorter.',
          priority: EventRecommendationPriority.medium,
          stage: EventSuccessStage.opening,
          moduleIds: ['host_script', 'guided_rotations', 'micro_pods'],
        ),
      );
    }

    if (scorecard.wingmanRequestCount > 0) {
      strengths.add(
        'Some guests trusted you enough to ask for an introduction.',
      );
    }

    if (scorecard.wingmanRequestRate >= 0.12) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'use_wingman_signal_live',
          title: 'Introduce people while the event is still going',
          rationale:
              'Many guests asked you to introduce them. It works best before people start to leave.',
          priority: EventRecommendationPriority.medium,
          stage: EventSuccessStage.activity,
          moduleIds: ['wingman_requests', 'guided_rotations'],
        ),
      );
    }

    if (scorecard.mutualMatchCount > 0 && scorecard.chatStartRate < 0.6) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'improve_first_message',
          title: 'Give people who picked each other something to say',
          rationale:
              'They picked each other, but many haven’t started to chat. Suggest a first message about something from the event.',
          priority: EventRecommendationPriority.medium,
          stage: EventSuccessStage.after,
          moduleIds: ['contextual_openers'],
        ),
      );
    } else if (scorecard.mutualMatchCount > 0) {
      strengths.add('Most people who picked each other started to chat.');
    }

    // No ratings read as 0.
    if (scorecard.averageWelcomeRating > 0 &&
        scorecard.averageWelcomeRating < 4.0) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'improve_host_welcome',
          title: 'Give a warmer welcome',
          rationale:
              'Guests gave the welcome a low rating. Say at the start what will happen, and that it’s fine to talk to anyone.',
          priority: EventRecommendationPriority.medium,
          stage: EventSuccessStage.opening,
          moduleIds: ['host_script'],
        ),
      );
    }

    if (scorecard.averageStructureRating > 0 &&
        scorecard.averageStructureRating < 3.8) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'right_size_structure',
          title: 'Change how much you plan for your guests',
          rationale:
              'Guests gave the way the event was run a low rating. Give them reasons to meet, but don’t plan every minute.',
          priority: EventRecommendationPriority.medium,
          stage: EventSuccessStage.activity,
          moduleIds: ['host_script', 'decomposed_feedback'],
        ),
      );
    }

    if (scorecard.feedbackResponseRate >= 0.4) {
      strengths.add('Enough guests gave feedback to trust this report.');
    } else if (scorecard.checkedInCount >= 5) {
      recommendations.add(
        const EventSuccessRecommendation(
          id: 'increase_feedback_response',
          title: 'Ask for feedback while the event is still fresh',
          rationale:
              'Fewer than 4 in 10 guests gave feedback. Ask the people who came soon after the event.',
          priority: EventRecommendationPriority.low,
          stage: EventSuccessStage.after,
          moduleIds: ['decomposed_feedback', 'host_analytics'],
        ),
      );
    }

    return EventSuccessBrief(
      scorecard: scorecard,
      recommendations: _sortRecommendations(recommendations),
      strengths: strengths,
    );
  }

  List<EventSuccessRecommendation> _sortRecommendations(
    List<EventSuccessRecommendation> recommendations,
  ) {
    final sorted = [...recommendations];
    sorted.sort(
      (a, b) => _priorityRank(a.priority).compareTo(_priorityRank(b.priority)),
    );
    return sorted;
  }

  int _priorityRank(EventRecommendationPriority priority) => switch (priority) {
    EventRecommendationPriority.critical => 0,
    EventRecommendationPriority.high => 1,
    EventRecommendationPriority.medium => 2,
    EventRecommendationPriority.low => 3,
  };
}
