import 'dart:typed_data';

import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_profiles/domain/form_profile_photo_preview.dart';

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

/// A private photo preview of [bytes] as the review screen receives one: a
/// 160 by 200 portrait, inside the 640 pixel cap the server sends.
FormProfilePhotoPreview photoPreviewFixture(Uint8List bytes) =>
    FormProfilePhotoPreview(bytes: bytes, width: 160, height: 200);
