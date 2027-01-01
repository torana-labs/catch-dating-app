/// Why a guest reports someone from their profile. Each [code] is a reason on
/// the safety team's list.
enum ProfileReportReason {
  harassment('harassment'),
  fakeProfile('fake_profile'),
  inappropriateContent('inappropriate_content'),
  other('other');

  const ProfileReportReason(this.code);

  final String code;
}
