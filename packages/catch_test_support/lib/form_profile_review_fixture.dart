import 'package:catch_dating_app/contexts/profiles/domain/form_profile.dart';

/// A claimable form profile review with no fields unless a test passes some.
/// The draft test and the review screen test both start from it.
FormProfileReview reviewFixture({
  List<FormProfileField> fields = const [],
  Map<String, Object?>? current,
}) => FormProfileReview(
  responseId: 'response',
  organizerId: 'org',
  cardRevision: 0,
  claimedAt: null,
  formTitle: 'RSVP escape',
  organizerName: 'RSVP',
  profileRevision: 4,
  intakeRevision: 2,
  termsVersion: 'form-profile-claim-v1',
  fields: fields,
  selectedCardQuestionIds: const [],
  currentProfile: current,
  currentLinkedinUrl: null,
);
