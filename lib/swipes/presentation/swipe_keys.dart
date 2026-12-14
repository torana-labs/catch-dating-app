import 'package:flutter/foundation.dart';

abstract final class SwipeKeys {
  static const passButton = ValueKey('catches.profile.pass');
  static const afterEventGroupChat = ValueKey('after_event.group_chat');
  static const afterEventNext = ValueKey('after_event.next_event');
  static const afterEventFollowOrganizer = ValueKey('after_event.follow');
  static const afterEventOrganizer = ValueKey('after_event.organizer');
  static const afterEventFinishProfile = ValueKey('after_event.finish_profile');

  static ValueKey<String> afterEventPerson(String uid) =>
      ValueKey('after_event.person.$uid');

  static ValueKey<String> afterEventRatingStar(int rating) =>
      ValueKey('after_event.rating.$rating');
}
