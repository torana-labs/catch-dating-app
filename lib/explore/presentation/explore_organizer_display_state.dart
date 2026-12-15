/// What an organiser's follow control shows: nothing until the content and
/// the session are known, a sign-in gate for guests, then Follow or
/// Following.
enum ExploreOrganizerMembershipActionState {
  hidden,
  signInGate,
  follow,
  following,
}

ExploreOrganizerMembershipActionState exploreOrganizerMembershipActionState({
  required bool contentVisible,
  required bool authResolved,
  required String? uid,
  required bool isFollowing,
}) {
  if (!contentVisible || !authResolved) {
    return ExploreOrganizerMembershipActionState.hidden;
  }
  if (uid == null) {
    return ExploreOrganizerMembershipActionState.signInGate;
  }
  return isFollowing
      ? ExploreOrganizerMembershipActionState.following
      : ExploreOrganizerMembershipActionState.follow;
}
