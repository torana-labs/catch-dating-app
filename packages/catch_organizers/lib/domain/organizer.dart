import 'package:catch_events/events.dart';
import 'package:catch_kernel/organizer_supply_capabilities.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'organizer.freezed.dart';
part 'organizer.g.dart';

enum OrganizerLifecycleStatus { active, archived }

enum OrganizerAppVisibility { discoverable, hidden }

/// Canonical organizer classification shared by clubs, communities,
/// individuals, event producers, venues, and brands.
enum OrganizerType { club, community, individual, eventProducer, venue, brand }

@freezed
abstract class Organizer with _$Organizer {
  const Organizer._();

  const factory Organizer({
    @JsonKey(includeToJson: false) required String id,
    @JsonKey(includeToJson: false) @Default(false) bool synthetic,
    @JsonKey(includeToJson: false) String? seedPrefix,
    required String name,
    required String description,
    required String location,
    @Default('') String locationCityId,
    @Default('') String locationMarketId,
    required String area,
    String? hostUserId,
    String? hostName,
    String? hostAvatarUrl,
    String? ownerUserId,
    @Default([]) List<String> hostUserIds,
    @Default([]) List<OrganizerHostProfile> hostProfiles,
    @TimestampConverter() required DateTime createdAt,
    String? imageUrl,
    String? profileImageUrl,
    @JsonKey(name: 'organizerPhotos')
    @Default([])
    List<UploadedPhoto> organizerPhotos,
    UploadedPhoto? logoPhoto,

    /// What the team wrote on their page. Only the server writes these.
    @JsonKey(name: 'publicNotes', includeToJson: false)
    @Default([])
    List<OrganizerNote> notes,
    @Default([]) List<String> tags,
    @JsonKey(name: 'followerCount') @Default(0) int memberCount,
    @Default(0.0) double rating,
    @Default(0) int reviewCount,
    @Default(0) int verifiedReviewCount,
    @NullableTimestampConverter() DateTime? nextEventAt,
    String? nextEventLabel,
    String? instagramHandle,
    String? phoneNumber,
    String? email,
    @Default(OrganizerLifecycleStatus.active) OrganizerLifecycleStatus status,
    @Default(false) bool archived,
    @NullableTimestampConverter() DateTime? archivedAt,
    String? archiveReason,
    @Default(OrganizerAppVisibility.hidden)
    OrganizerAppVisibility appVisibility,
    OrganizerOwnership? ownership,
    OrganizerClaim? claim,
    OrganizerPublicPage? publicPage,
    OrganizerProvenance? provenance,
    @JsonKey(readValue: readOrganizerSupplyCapabilities)
    @Default(OrganizerSupplyCapabilities.claimedManaged())
    OrganizerSupplyCapabilities supplyCapabilities,
    @JsonKey(name: 'organizerType')
    @Default(OrganizerType.club)
    OrganizerType organizerType,
    String? publicCategoryLabel,
    @Default(OrganizerHostDefaults()) OrganizerHostDefaults hostDefaults,

    /// Whether the organizer says its events are women-led. Only the server
    /// writes it.
    @JsonKey(fromJson: WomenLed.fromField, includeToJson: false)
    WomenLed? womenLed,
  }) = _Organizer;

  factory Organizer.fromJson(Map<String, dynamic> json) =>
      _$OrganizerFromJson(json);

  String? get ownerOrPrimaryHostUserId => ownerUserId ?? hostUserId;

  String get displayHostName {
    final trimmedHostName = hostName?.trim();
    if (trimmedHostName != null && trimmedHostName.isNotEmpty) {
      return trimmedHostName;
    }
    return name;
  }

  bool isOwnedBy(String? uid) => uid != null && uid == ownerOrPrimaryHostUserId;

  bool isHostedBy(String? uid) {
    if (uid == null) return false;
    // Match callable and rule authority. Display profiles may outlive a seat.
    return uid == hostUserId || uid == ownerUserId || hostUserIds.contains(uid);
  }

  List<OrganizerHostProfile> get displayHostProfiles {
    if (hostProfiles.isNotEmpty) return hostProfiles;
    final primaryHostUserId = hostUserId;
    if (primaryHostUserId == null) return const [];
    return [
      OrganizerHostProfile(
        uid: primaryHostUserId,
        displayName: displayHostName,
        avatarUrl: hostAvatarUrl,
        role: OrganizerHostRole.owner,
      ),
    ];
  }

  String? get primaryOrganizerPhotoUrl {
    if (organizerPhotos.isNotEmpty) return organizerPhotos.first.url;
    return imageUrl;
  }

  int get followerCount => memberCount;

  /// The rating with the reviews behind it, or null before there are any.
  /// Only reviews from people who attended move the rating, so a screen shows
  /// it with their count, never with [reviewCount], which counts every review.
  ({double average, int count})? get verifiedRating =>
      verifiedReviewCount > 0 && rating > 0
      ? (average: rating, count: verifiedReviewCount)
      : null;

  String? get logoPhotoUrl => logoPhoto?.thumbnailOrUrl ?? profileImageUrl;

  bool get isAppDiscoverable =>
      appVisibility == OrganizerAppVisibility.discoverable &&
      status == OrganizerLifecycleStatus.active &&
      !archived;

  OrganizerAuthority get organizerAuthority => OrganizerAuthority.resolve(
    hasLegacyOwner:
        ownerOrPrimaryHostUserId != null ||
        hostUserIds.isNotEmpty ||
        hostProfiles.isNotEmpty,
    ownership: ownership,
    claim: claim,
    publicPage: publicPage,
    provenance: provenance,
  );

  /// Public consumer routes require both app visibility and an authority state
  /// that has not been suppressed or removed. Web publication/indexing remains
  /// a separate capability because QA/noindex pages may still be previewed.
  bool get isPubliclyBrowseable =>
      !synthetic && isAppDiscoverable && !organizerAuthority.blocksPublicRead;
}

enum OrganizerHostRole { owner, host }

@freezed
abstract class OrganizerHostProfile with _$OrganizerHostProfile {
  const factory OrganizerHostProfile({
    required String uid,
    required String displayName,
    String? avatarUrl,
    @Default(OrganizerHostRole.host) OrganizerHostRole role,
  }) = _OrganizerHostProfile;

  factory OrganizerHostProfile.fromJson(Map<String, dynamic> json) =>
      _$OrganizerHostProfileFromJson(json);
}
