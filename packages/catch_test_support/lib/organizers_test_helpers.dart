import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/organizer_signup_source.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_profiles/domain/profile_photo.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

Organizer buildOrganizer({
  String id = 'club-1',
  String name = 'Stride Social',
  String description = 'Morning runners who like easy city loops.',
  String location = 'in-mh-mumbai',
  String? locationCityId,
  String? locationMarketId,
  String area = 'Bandra',
  String? hostUserId = 'host-1',
  String? hostName = 'Host',
  String? hostAvatarUrl,
  String? ownerUserId,
  List<String>? hostUserIds,
  List<OrganizerHostProfile>? hostProfiles,
  DateTime? createdAt,
  String? imageUrl,
  String? profileImageUrl,
  List<UploadedPhoto> organizerPhotos = const [],
  UploadedPhoto? logoPhoto,
  List<String> tags = const ['social'],
  int memberCount = 1,
  double rating = 0,
  int reviewCount = 0,
  // Every review is from someone who attended unless a test says otherwise.
  int? verifiedReviewCount,
  DateTime? nextEventAt,
  String? nextEventLabel,
  String? instagramHandle,
  String? phoneNumber,
  String? email,
  OrganizerHostDefaults? hostDefaults,
  OrganizerAppVisibility appVisibility = OrganizerAppVisibility.discoverable,
}) {
  return Organizer(
    id: id,
    name: name,
    description: description,
    location: location,
    locationCityId: locationCityId ?? _cityIdForMarket(location),
    locationMarketId: locationMarketId ?? location,
    area: area,
    hostUserId: hostUserId,
    hostName: hostName,
    hostAvatarUrl: hostAvatarUrl,
    ownerUserId: ownerUserId,
    hostUserIds: hostUserIds ?? const [],
    hostProfiles: hostProfiles ?? const [],
    createdAt: createdAt ?? DateTime(2025),
    imageUrl: imageUrl,
    profileImageUrl: profileImageUrl,
    organizerPhotos: organizerPhotos,
    logoPhoto: logoPhoto,
    tags: tags,
    memberCount: memberCount,
    rating: rating,
    reviewCount: reviewCount,
    verifiedReviewCount: verifiedReviewCount ?? reviewCount,
    nextEventAt: nextEventAt,
    nextEventLabel: nextEventLabel,
    instagramHandle: instagramHandle,
    phoneNumber: phoneNumber,
    email: email,
    hostDefaults: hostDefaults ?? const OrganizerHostDefaults(),
    appVisibility: appVisibility,
  );
}

FakeOrganizersRepository seededOrganizersRepository(Organizer organizer) =>
    FakeOrganizersRepository()..organizersById[organizer.id] = organizer;

String _cityIdForMarket(String marketId) => switch (marketId) {
  'in-dl-delhi-ncr' => 'in-dl-delhi',
  _ => marketId,
};

UserProfile buildUser({
  required String uid,
  String name = 'Runner',
  String email = 'runner@example.com',
  List<String> photoUrls = const [],
}) {
  return UserProfile(
    uid: uid,
    email: email,
    name: name,
    dateOfBirth: DateTime(1995, 6, 15),
    gender: Gender.man,
    phoneNumber: '+10000000000',
    profileComplete: true,
    interestedInGenders: const [Gender.woman],
    profilePhotos: [
      for (final indexed in photoUrls.indexed)
        ProfilePhoto.uploaded(
          position: indexed.$1,
          url: indexed.$2,
          storagePath: 'test-profiles/$uid/${indexed.$1}.jpg',
          now: DateTime(2026),
        ),
    ],
    activityPreferences: const ActivityPreferences(
      running: RunningPreferences(version: currentRunPreferencesVersion),
    ),
  );
}

Event buildEvent({
  String id = 'event-1',
  String organizerId = 'club-1',
  DateTime? startTime,
  DateTime? endTime,
  int priceInPaise = 0,
  int? bookedCount,
  int? checkedInCount,
  int? waitlistedCount,
}) {
  final start = startTime ?? DateTime.now().add(const Duration(hours: 2));
  return Event(
    id: id,
    organizerId: organizerId,
    startTime: start,
    endTime: endTime ?? start.add(const Duration(hours: 1)),
    meetingPoint: 'Start',
    meetingLocation: const EventMeetingLocation(
      name: 'Start',
      latitude: 19.0608,
      longitude: 72.8365,
    ),
    startingPointLat: 19.0608,
    startingPointLng: 72.8365,
    distanceKm: 5,
    pace: PaceLevel.easy,
    capacityLimit: 20,
    description: 'Easy paced event.',
    priceInPaise: priceInPaise,
    bookedCount: bookedCount,
    checkedInCount: checkedInCount,
    waitlistedCount: waitlistedCount,
  );
}

Review buildReview({
  String id = 'review-1',
  String organizerId = 'club-1',
  String reviewerUserId = 'runner-1',
  String reviewerName = 'Runner 1',
  int rating = 5,
  String comment = 'Loved it.',
  DateTime? createdAt,
}) {
  return Review(
    id: id,
    organizerId: organizerId,
    reviewerUserId: reviewerUserId,
    reviewerName: reviewerName,
    rating: rating,
    comment: comment,
    createdAt: createdAt ?? DateTime(2025, 1, 2),
  );
}

Future<void> pumpTestApp(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: MaterialSdkBridge.builder(),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump();
}

class FakeOrganizersRepository implements OrganizersRepository {
  String generatedId = 'generated-club-id';
  Completer<String>? createOrganizerCompleter;
  int createOrganizerCallCount = 0;
  String? joinedOrganizerId;
  String? leftOrganizerId;
  String? notificationsOrganizerId;
  String? addedHostOrganizerId;
  String? addedHostUid;
  String? addedHostPhoneNumber;
  String? removedHostOrganizerId;
  String? removedHostUid;
  String? transferredOwnershipOrganizerId;
  String? transferredOwnershipUid;
  String? startedConversationOrganizerId;
  String? startedConversationHostUid;
  String? startedConversationEventId;
  String nextHostConversationMatchId = 'host-inquiry-match-id';
  bool? notificationsEnabled;
  Object? createError;
  Object? joinError;
  Object? leaveError;
  Object? updateError;
  CreateOrganizerCall? lastCreateCall;
  String? lastUpdatedOrganizerId;
  Map<String, dynamic>? lastUpdatedFields;

  final Map<String, Organizer> organizersById = {};
  final Map<String, List<Organizer>> organizersByLocation = {};
  final List<List<String>> watchOrganizersByIdsCalls = [];

  @override
  String generateId() => generatedId;

  @override
  Future<String> createOrganizer({
    String? organizerId,
    required String name,
    required String description,
    required String location,
    required String area,
    OrganizerType organizerType = OrganizerType.club,
    String? imageUrl,
    String? profileImageUrl,
    String? instagramHandle,
    String? phoneNumber,
    String? email,
    OrganizerHostDefaults? hostDefaults,
    OrganizerSignupSource? signupSource,
  }) async {
    createOrganizerCallCount += 1;
    if (createError != null) {
      throw createError!;
    }
    final pendingCreate = createOrganizerCompleter;
    if (pendingCreate != null) {
      await pendingCreate.future;
    }
    final resolvedOrganizerId = organizerId ?? generatedId;
    lastCreateCall = CreateOrganizerCall(
      organizerId: resolvedOrganizerId,
      name: name,
      description: description,
      location: location,
      area: area,
      organizerType: organizerType,
      imageUrl: imageUrl,
      profileImageUrl: profileImageUrl,
      instagramHandle: instagramHandle,
      phoneNumber: phoneNumber,
      email: email,
      hostDefaults: hostDefaults ?? const OrganizerHostDefaults(),
      signupSource: signupSource,
    );
    return resolvedOrganizerId;
  }

  @override
  Future<Organizer?> fetchOrganizer(String id) async => organizersById[id];

  @override
  Future<void> joinOrganizer(String organizerId) async {
    if (joinError != null) {
      throw joinError!;
    }
    joinedOrganizerId = organizerId;
  }

  @override
  Future<void> leaveOrganizer(String organizerId) async {
    if (leaveError != null) {
      throw leaveError!;
    }
    leftOrganizerId = organizerId;
  }

  @override
  Future<void> setOrganizerPushNotifications({
    required String organizerId,
    required bool enabled,
  }) async {
    notificationsOrganizerId = organizerId;
    notificationsEnabled = enabled;
  }

  @override
  Future<void> updateOrganizer({
    required String organizerId,
    required UpdateOrganizerPatch patch,
  }) async {
    if (updateError != null) {
      throw updateError!;
    }
    lastUpdatedOrganizerId = organizerId;
    lastUpdatedFields = Map<String, dynamic>.from(patch.toFieldsJson());
  }

  @override
  Stream<Organizer?> watchOrganizer(String id) =>
      Stream.value(organizersById[id]);

  @override
  Stream<List<Organizer>> watchOrganizersByLocation(String location) =>
      Stream.value(organizersByLocation[location] ?? const []);

  @override
  Stream<List<Organizer>> watchOrganizersByLocationSortedByRating(
    String location,
  ) {
    final organizers = <Organizer>[
      ...(organizersByLocation[location] ?? const <Organizer>[]),
    ]..sort((a, b) => b.rating.compareTo(a.rating));
    return Stream.value(organizers);
  }

  @override
  Stream<List<Organizer>> watchOrganizersHostedBy(String uid) => Stream.value(
    organizersById.values
        .where((organizer) => organizer.isHostedBy(uid))
        .toList(),
  );

  @override
  Stream<List<Organizer>> watchOrganizersOwnedBy(String uid) => Stream.value(
    organizersById.values
        .where((organizer) => organizer.isOwnedBy(uid))
        .toList(),
  );

  @override
  Stream<List<Organizer>> watchOrganizersByIds({
    required List<String> organizerIds,
  }) {
    watchOrganizersByIdsCalls.add(List.unmodifiable(organizerIds));
    return Stream.value([
      for (final id in organizerIds)
        if (organizersById[id] != null) organizersById[id]!,
    ]);
  }

  @override
  Stream<List<Organizer>> watchOrganizersForMessagingByIds({
    required List<String> organizerIds,
  }) {
    watchOrganizersByIdsCalls.add(List.unmodifiable(organizerIds));
    return Stream.value([
      for (final id in organizerIds)
        if (organizersById[id] != null) organizersById[id]!,
    ]);
  }

  @override
  Future<void> addOrganizerHost({
    required String organizerId,
    String? uid,
    String? phoneNumber,
  }) async {
    addedHostOrganizerId = organizerId;
    addedHostUid = uid;
    addedHostPhoneNumber = phoneNumber;
  }

  @override
  Future<void> removeOrganizerHost({
    required String organizerId,
    required String uid,
  }) async {
    removedHostOrganizerId = organizerId;
    removedHostUid = uid;
  }

  @override
  Future<void> transferOrganizerOwnership({
    required String organizerId,
    required String uid,
  }) async {
    transferredOwnershipOrganizerId = organizerId;
    transferredOwnershipUid = uid;
  }

  @override
  Future<String> startOrganizerConversation({
    required String organizerId,
    required String hostUid,
    String? eventId,
  }) async {
    startedConversationOrganizerId = organizerId;
    startedConversationHostUid = hostUid;
    startedConversationEventId = eventId;
    return nextHostConversationMatchId;
  }
}

class CreateOrganizerCall {
  const CreateOrganizerCall({
    required this.organizerId,
    required this.name,
    required this.description,
    required this.location,
    required this.area,
    this.organizerType = OrganizerType.club,
    this.imageUrl,
    this.profileImageUrl,
    this.instagramHandle,
    this.phoneNumber,
    this.email,
    this.hostDefaults = const OrganizerHostDefaults(),
    this.signupSource,
  });

  final String organizerId;
  final String name;
  final String description;
  final String location;
  final String area;
  final OrganizerType organizerType;
  final String? imageUrl;
  final String? profileImageUrl;
  final String? instagramHandle;
  final String? phoneNumber;
  final String? email;
  final OrganizerHostDefaults hostDefaults;
  final OrganizerSignupSource? signupSource;
}

class FakeImageUploadRepository implements ImageUploadRepository {
  FakeImageUploadRepository({
    this.pickedImage,
    List<XFile>? pickedImages,
    this.uploadResult = 'https://example.com/club-cover.jpg',
  }) : pickedImages = pickedImages ?? const [];

  XFile? pickedImage;
  List<XFile> pickedImages;
  Object? pickError;
  Object? uploadError;
  String uploadResult;
  String? lastUploadUid;
  String? lastUploadOrganizerId;
  String? lastUploadEventId;
  int? lastUploadPosition;
  XFile? lastUploadedImage;
  final uploadedOrganizerPhotoPositions = <int>[];
  final uploadedOrganizerPhotoImages = <XFile>[];
  final uploadedOrganizerMediaIds = <String>[];
  final failingOrganizerMediaIds = <String>{};

  @override
  Future<XFile?> pickImage({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
  }) async {
    if (pickError != null) {
      throw pickError!;
    }
    return pickedImage;
  }

  @override
  Future<List<XFile>> pickImages({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
    int? limit,
  }) async {
    if (pickError != null) {
      throw pickError!;
    }
    return limit == null ? pickedImages : pickedImages.take(limit).toList();
  }

  @override
  Future<String> upload({
    required String storagePath,
    required XFile image,
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadedImage = image;
    return uploadResult;
  }

  @override
  Future<UploadedImage> uploadWithMetadata({
    required String storagePath,
    required XFile image,
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    Map<String, String>? customMetadata,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
    bool requireJpeg = false,
    bool resolveDownloadUrl = true,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadedImage = image;
    return UploadedImage(
      url: resolveDownloadUrl ? uploadResult : '',
      storagePath: '$storagePath.jpg',
    );
  }

  @override
  Future<String> stageEventHostPhoto({
    required String eventId,
    required String photoId,
    required String uploaderUid,
    required XFile image,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadedImage = image;
    return 'events/$eventId/hostPhotoUploads/$photoId/original.jpg';
  }

  @override
  Future<UploadedImage> uploadOrganizerPhoto({
    String? uid,
    required String organizerId,
    required int position,
    required XFile image,
    String? mediaId,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    if (mediaId != null) uploadedOrganizerMediaIds.add(mediaId);
    if (mediaId != null && failingOrganizerMediaIds.remove(mediaId)) {
      throw StateError('upload failed for $mediaId');
    }
    lastUploadUid = uid;
    lastUploadOrganizerId = organizerId;
    lastUploadPosition = position;
    lastUploadedImage = image;
    uploadedOrganizerPhotoPositions.add(position);
    uploadedOrganizerPhotoImages.add(image);
    onProgress?.call(
      const ImageUploadProgress(
        stage: ImageUploadJobStage.uploading,
        fraction: 1,
      ),
    );
    final resolvedMediaId = mediaId ?? 'test-media';
    return UploadedImage(
      url: uploadResult,
      storagePath:
          'organizers/$organizerId/media/$resolvedMediaId/original.jpg',
    );
  }

  @override
  Future<UploadedImage> uploadOrganizerLogo({
    String? uid,
    required String organizerId,
    required XFile image,
    String? mediaId,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadUid = uid;
    lastUploadOrganizerId = organizerId;
    lastUploadPosition = 0;
    lastUploadedImage = image;
    onProgress?.call(
      const ImageUploadProgress(
        stage: ImageUploadJobStage.uploading,
        fraction: 1,
      ),
    );
    final resolvedMediaId = mediaId ?? 'test-logo';
    return UploadedImage(
      url: uploadResult,
      storagePath: 'organizers/$organizerId/logo/$resolvedMediaId/original.jpg',
    );
  }

  @override
  Future<String> uploadOrganizerCover({
    required String uid,
    required String organizerId,
    required XFile image,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadUid = uid;
    lastUploadOrganizerId = organizerId;
    lastUploadedImage = image;
    return uploadResult;
  }

  @override
  Future<String> uploadOrganizerProfileImage({
    required String uid,
    required String organizerId,
    required XFile image,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadUid = uid;
    lastUploadOrganizerId = organizerId;
    lastUploadedImage = image;
    return uploadResult;
  }

  @override
  Future<String> uploadEventPhoto({
    String? uid,
    String? organizerId,
    required String eventId,
    int position = 0,
    required XFile image,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadUid = uid;
    lastUploadOrganizerId = organizerId;
    lastUploadEventId = eventId;
    lastUploadPosition = position;
    lastUploadedImage = image;
    return uploadResult;
  }

  @override
  Future<UploadedImage> uploadEventPhotoForRecovery({
    required String eventId,
    required int position,
    required XFile image,
    required String mediaId,
  }) => uploadEventPhotoWithMetadata(
    eventId: eventId,
    position: position,
    image: image,
    mediaId: mediaId,
  );

  @override
  Future<UploadedImage> uploadEventPhotoWithMetadata({
    required String eventId,
    required int position,
    required XFile image,
    String? mediaId,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadEventId = eventId;
    lastUploadPosition = position;
    lastUploadedImage = image;
    final resolvedMediaId = mediaId ?? 'test-media';
    return UploadedImage(
      url: uploadResult,
      storagePath: 'events/$eventId/media/$resolvedMediaId/original.jpg',
    );
  }

  @override
  Future<String> uploadUserPhoto({
    required String uid,
    required int index,
    required XFile image,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadedImage = image;
    return uploadResult;
  }

  @override
  Future<UploadedImage> uploadUserProfilePhoto({
    required String uid,
    required int index,
    required XFile image,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadedImage = image;
    return UploadedImage(
      url: uploadResult,
      storagePath: 'users/$uid/photos/${index}_test.jpg',
    );
  }

  @override
  Future<String> uploadChatImage({
    required String matchId,
    required String messageId,
    required String uploaderUid,
    required XFile image,
  }) async => (await uploadChatImageWithMetadata(
    matchId: matchId,
    messageId: messageId,
    uploaderUid: uploaderUid,
    image: image,
  )).url;

  @override
  Future<UploadedImage> uploadChatImageWithMetadata({
    required String matchId,
    required String messageId,
    required String uploaderUid,
    required XFile image,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    lastUploadedImage = image;
    return UploadedImage(
      url: uploadResult,
      storagePath: 'matches/$matchId/images/${messageId}_test.jpg',
    );
  }

  final deletedStoragePaths = <String>[];

  @override
  Future<void> deleteByPathChecked(String storagePath) =>
      deleteByPath(storagePath);

  @override
  Future<void> deleteByPath(String storagePath) async {
    deletedStoragePaths.add(storagePath);
  }
}

class TestNavigatorObserver extends NavigatorObserver {
  final poppedRoutes = <Route<dynamic>>[];

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    poppedRoutes.add(route);
    super.didPop(route, previousRoute);
  }
}
