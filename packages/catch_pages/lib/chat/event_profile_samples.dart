import 'package:catch_messaging/domain/event_chat_profile.dart';
import 'package:catch_pages/chat/event_profile_controller.dart';
import 'package:catch_ui/catch_ui.dart';

/// Made-up profiles of the usual shape, which the event profile pages load as
/// grey shapes. Nobody ever reads them.
final _sampleFields = [
  EventProfileField(id: 'occupation', value: CatchSkeleton.sampleMetadataText),
  EventProfileField(id: 'occupation', value: CatchSkeleton.sampleMetadataText),
];

final eventProfileEditorSample = EventProfileEditorState(
  uid: 'sample',
  settings: EventProfileSettings(
    eventId: 'sample',
    organizerId: null,
    revision: 0,
    selection: null,
    canShare: true,
    profileRevision: 0,
    membershipRevision: null,
    coreFields: _sampleFields,
    photoIds: const [],
  ),
  cards: const [],
  nextCursor: null,
  card: null,
);

final eventParticipantProfileSample = EventParticipantProfile(
  eventId: 'sample',
  participantUid: 'sample',
  displayName: CatchSkeleton.samplePersonName,
  introduction: CatchSkeleton.sampleDescriptionText,
  coreFields: _sampleFields,
  cardFields: const [],
  photo: null,
);
