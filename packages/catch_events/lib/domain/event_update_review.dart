/// What an update to an event's guests would do, or did. The words are the
/// server's, the same on every surface.
class EventUpdateReview {
  const EventUpdateReview({
    required this.status,
    required this.previewHash,
    required this.headline,
    required this.lines,
    required this.recipientCount,
    required this.partial,
  });

  factory EventUpdateReview.fromCallableData(Object? data) {
    if (data case {
      'status': final String status,
      'previewHash': final String previewHash,
      'summary': {
        'headline': final String headline,
        'lines': final List<Object?> lines,
      },
      'result': final Map<Object?, Object?> result,
    }) {
      return EventUpdateReview(
        status: switch (status) {
          'previewed' => EventUpdateStatus.ready,
          'refused' => EventUpdateStatus.refused,
          'applied' || 'replayed' => EventUpdateStatus.sent,
          _ => throw FormatException('Unknown event update status: $status'),
        },
        previewHash: previewHash,
        headline: headline,
        lines: List.unmodifiable(lines.cast<String>()),
        recipientCount: (result['recipientCount'] as num?)?.toInt() ?? 0,
        partial: switch (result['delivery']) {
          {'status': 'partial'} => true,
          _ => false,
        },
      );
    }
    throw const FormatException('Event update response was incomplete.');
  }

  final EventUpdateStatus status;

  /// Names exactly what was shown; sending needs it.
  final String previewHash;
  final String headline;
  final List<String> lines;
  final int recipientCount;

  /// It was sent, but not everyone got it.
  final bool partial;
}

enum EventUpdateStatus { ready, refused, sent }
