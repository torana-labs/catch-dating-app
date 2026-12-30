/// Hand-written helpers that accompany the generated [OrganizerFollow] data
/// shape (emitted from `contracts/firestore/organizer_follows.schema.json` by
/// `tool/contracts/generate_domain_classes.mjs`).
///
/// @internal Builds the id of a follow for fake follow lists; the server writes the real ones.
String organizerFollowId({required String organizerId, required String uid}) =>
    '${organizerId}_$uid';
