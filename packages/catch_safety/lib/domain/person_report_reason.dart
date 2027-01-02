/// Why someone reports a person: the one list every report offers. Each [code]
/// is a reason on the safety team's list (`DEFAULT_SAFETY_REASONS` in
/// `functions/src/domain/safety/safetyPolicy.ts`), which decides what is
/// urgent.
enum PersonReportReason {
  assault('assault', threatensSafety: true),
  stalking('stalking', threatensSafety: true),
  threats('threats', threatensSafety: true),
  intimateImages('intimate_images', threatensSafety: true),
  minor('minor', threatensSafety: true),
  fraud('fraud', threatensSafety: true),
  harassment('harassment'),
  unwantedContact('unwanted_contact'),
  hate('hate'),
  fakeProfile('fake_profile'),
  inappropriateContent('inappropriate_content'),
  spam('spam'),
  other('other');

  const PersonReportReason(this.code, {this.threatensSafety = false});

  final String code;

  /// Listed first, under its own heading.
  final bool threatensSafety;
}
