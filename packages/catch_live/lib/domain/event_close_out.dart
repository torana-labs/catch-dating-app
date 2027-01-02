import 'package:meta/meta.dart';

/// Whether the host sends a thank-you, as `eventCloseOuts/{eventId}` holds it.
/// An event not closed out yet reads as [EventCloseOut.none].
@immutable
class EventCloseOut {
  const EventCloseOut({required this.revision, required this.thankYouAtLocal});

  static const none = EventCloseOut(revision: 0, thankYouAtLocal: null);

  /// Reads the stored document; anything missing or malformed reads as off.
  factory EventCloseOut.fromFirestore(Map<String, Object?>? data) {
    if (data == null) return none;
    final thankYou = data['thankYou'];
    final revision = data['revision'];
    return EventCloseOut(
      revision: revision is int && revision > 0 ? revision : 0,
      thankYouAtLocal: thankYou is Map && thankYou['sendAtLocal'] is String
          ? thankYou['sendAtLocal'] as String
          : null,
    );
  }

  /// The close-out's fence for the next save.
  final int revision;

  /// The local time the thank-you goes, `HH:mm`; null when it does not.
  final String? thankYouAtLocal;
}
