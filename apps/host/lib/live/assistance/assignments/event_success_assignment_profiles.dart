import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_profiles/domain/public_profile.dart';

/// Someone in the groups or pairs a host changes by hand. The name is null when
/// their profile could not be read.
typedef EventSuccessAssignmentGuest = ({
  String uid,
  String? name,
  String? photoUrl,
});

/// The ids of everyone in [assignments], in a steady order.
List<String> eventSuccessAssignmentParticipantUids(
  List<EventSuccessAssignment> assignments,
) => <String>{
  for (final assignment in assignments) ...[
    assignment.uid,
    ...assignment.allPeerUids,
  ],
}.toList()..sort();

/// Everyone in [assignments], by name; anyone without one comes last.
List<EventSuccessAssignmentGuest> eventSuccessAssignmentGuests(
  List<EventSuccessAssignment> assignments,
  List<PublicProfile> profiles,
) {
  final known = {for (final profile in profiles) profile.uid: profile};
  final guests = [
    for (final uid in eventSuccessAssignmentParticipantUids(assignments))
      (
        uid: uid,
        name: known[uid]?.name,
        photoUrl: known[uid]?.primaryPhotoThumbnailUrl,
      ),
  ];
  String order(EventSuccessAssignmentGuest guest) => switch (guest.name) {
    final name? => '0${name.toLowerCase()}',
    null => '1${guest.uid}',
  };
  return guests..sort((a, b) => order(a).compareTo(order(b)));
}
