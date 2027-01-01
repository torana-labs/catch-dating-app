import 'package:catch_messaging/domain/event_chat.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _access({String? current}) => {
  'eventId': 'event',
  'organizerId': 'organizer',
  'title': 'Coffee afternoon',
  'role': 'attendee',
  'room': {'status': 'open', 'revision': 1},
  'membership': {'status': 'notJoined', 'revision': 0},
  'canManage': false,
  'canJoin': true,
  'canReadMessages': false,
  'canPostMessages': false,
  'profileClaimRequired': false,
  'profileClaimed': true,
  'termsVersion': 'event-chat-v1',
  'currentTermsVersion': ?current,
};

void main() {
  test('joining sends the version of the words the app shows', () {
    for (final (current, shown) in [
      // A server that only knows the first words.
      (null, 'event-chat-v1'),
      ('event-chat-v2', 'event-chat-v2'),
      // Newer words than this app has: it shows, and sends, the first.
      ('event-chat-v3', 'event-chat-v1'),
    ]) {
      final json = _access(current: current);
      for (final access in [
        EventChatAccess.fromMap(json),
        EventChatAccess.fromDirectoryEntry(json, now: DateTime(2027)),
      ]) {
        expect(access.joinTermsVersion, shown, reason: '$current');
        expect(access.showsCurrentTerms, shown == 'event-chat-v2');
      }
    }
  });
}
