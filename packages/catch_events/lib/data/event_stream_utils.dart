import 'package:catch_events/domain/event.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Guests read the public copy at `publicEvents/{id}` (#1666), whose fields
/// match `events/{id}` except that a price hidden until booking opens is left
/// out. The apps then show the hidden-price label, so the copy decodes with a
/// zero price rather than failing.
Map<String, dynamic> eventJsonForDecode(Map<String, dynamic> data) =>
    data['priceInPaise'] is! int && data['priceHiddenUntilBookingOpens'] == true
    ? {...data, 'priceInPaise': 0}
    : data;

/// Public rich-event reads cannot decode a private first-save event. The
/// manager's private basics reader uses its own authorized projection.
Event? publishedRichEvent(DocumentSnapshot<Map<String, dynamic>> snapshot) {
  final raw = snapshot.data();
  final data = raw == null ? null : eventJsonForDecode(raw);
  if (data == null ||
      data['publicationState'] != 'published' ||
      (data['organizerId'] is! String && data['organizerId'] is! String) ||
      data['startTime'] is! Timestamp ||
      data['endTime'] is! Timestamp ||
      data['meetingPoint'] is! String ||
      data['distanceKm'] is! num ||
      data['pace'] is! String ||
      data['capacityLimit'] is! int ||
      data['description'] is! String ||
      data['priceInPaise'] is! int) {
    return null;
  }
  return Event.fromJson({...data, 'id': snapshot.id});
}

/// Attach rich decoding only after the public query has been constrained.
Query<Event> decodePublishedEventQuery(Query<Map<String, dynamic>> query) =>
    query.withConverter<Event>(
      fromFirestore: (snapshot, _) => Event.fromJson({
        ...eventJsonForDecode(snapshot.data()!),
        'id': snapshot.id,
      }),
      toFirestore: (event, _) => event.toJson(),
    );
