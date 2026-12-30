import 'package:catch_l10n/l10n.dart';

enum EventAdmissionPreset {
  openCapacity,
  inviteOnly,
  requestToJoin,
  requestToJoinMembersExempt,
  balancedSingles,
}

extension EventAdmissionPresetX on EventAdmissionPreset {
  bool get requiresReview =>
      this == EventAdmissionPreset.requestToJoin ||
      this == EventAdmissionPreset.requestToJoinMembersExempt;

  String title(AppLocalizations l10n) => switch (this) {
    EventAdmissionPreset.openCapacity =>
      l10n.hostsCreateEventPolicyStateTitleOpenCapacity,
    EventAdmissionPreset.inviteOnly =>
      l10n.hostsCreateEventPolicyStateTitleInviteOnly,
    EventAdmissionPreset.requestToJoin =>
      l10n.hostsCreateEventPolicyStateTitleRequestToJoin,
    EventAdmissionPreset.requestToJoinMembersExempt =>
      l10n.hostsCreateEventPolicyStateTitleMembersSkipReview,
    EventAdmissionPreset.balancedSingles =>
      l10n.hostsCreateEventPolicyStateTitleBalancedSingles,
  };

  String description(AppLocalizations l10n) => switch (this) {
    EventAdmissionPreset.openCapacity =>
      l10n.hostsCreateEventPolicyStateDescriptionAnyoneEligibleCanBook,
    EventAdmissionPreset.inviteOnly =>
      l10n.hostsCreateEventPolicyStateDescriptionOnlyPeopleWithThe,
    EventAdmissionPreset.requestToJoin =>
      l10n.hostsCreateEventPolicyStateDescriptionPeopleRequestASpot,
    EventAdmissionPreset.requestToJoinMembersExempt =>
      l10n.hostsCreateEventPolicyStateDescriptionMembersSkipReview,
    EventAdmissionPreset.balancedSingles =>
      l10n.hostsCreateEventPolicyStateDescriptionStraightMenAndWomen,
  };
}
