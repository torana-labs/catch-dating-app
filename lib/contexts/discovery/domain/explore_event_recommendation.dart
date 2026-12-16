import 'package:catch_dating_app/contexts/events/events.dart';

/// Why Explore picked an event for the viewer. The screen words it; the
/// ranker only says which signal won.
enum ExploreRecommendationReason {
  /// From an organiser the viewer follows, with no stronger signal.
  followed,

  /// Close to a distance the viewer prefers.
  distance,

  /// Inside the viewer's pace range.
  pace,

  /// At the time of day the viewer usually goes out.
  morning,
  afternoon,
  evening,

  /// Starts a short way from the viewer.
  nearby,
}

class ExploreEventRecommendation {
  const ExploreEventRecommendation({
    required this.event,
    required this.organizerName,
    required this.reason,
    required this.score,
  });

  final Event event;
  final String organizerName;
  final ExploreRecommendationReason reason;
  final double score;
}
