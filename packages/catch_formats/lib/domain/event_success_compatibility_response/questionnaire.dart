part of '../event_success_compatibility_response.dart';

abstract final class EventSuccessCompatibilityQuestionnaire {
  static List<EventSuccessCompatibilityQuestion> questionsFor(
    EventSuccessQuestionnaireConfig config,
  ) => config.normalized().questions;

  static Set<String> answerIdsFor(EventSuccessQuestionnaireConfig config) =>
      questionsFor(config).expand((question) => question.options).map((option) {
        return option.id;
      }).toSet();

  static List<String> normalizedAnswerIds(
    Iterable<String> rawAnswerIds, {
    EventSuccessQuestionnaireConfig config =
        const EventSuccessQuestionnaireConfig(),
  }) {
    final allowedAnswerIds = answerIdsFor(config);
    final selectedByQuestion = <String, String>{};
    for (final answerId in rawAnswerIds) {
      if (!allowedAnswerIds.contains(answerId)) continue;
      final questionId = questionIdForAnswer(answerId, config: config);
      if (questionId == null) continue;
      selectedByQuestion[questionId] = answerId;
    }
    return [
      for (final question in questionsFor(config))
        if (selectedByQuestion[question.id] != null)
          selectedByQuestion[question.id]!,
    ];
  }

  static String? questionIdForAnswer(
    String answerId, {
    EventSuccessQuestionnaireConfig config =
        const EventSuccessQuestionnaireConfig(),
  }) {
    for (final question in questionsFor(config)) {
      for (final option in question.options) {
        if (option.id == answerId) return question.id;
      }
    }
    return null;
  }
}
