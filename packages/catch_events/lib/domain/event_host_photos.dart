import 'package:meta/meta.dart';

/// Who is asking for an event's host photos.
///
/// `host` is an organizer owner or manager, who may add and remove photos;
/// `guest` is a guest who checked in, who may add photos when the host lets
/// guests; everyone else is `none` and sees no photos.
enum EventHostPhotoAccess { host, guest, none }

/// Why a photo waits for the host: the automatic check wasn't sure, the check
/// couldn't run, or someone reported it.
enum EventPhotoHeldReason { flagged, unscreened, reported }

/// One photo the event's host team or a guest shared with checked-in guests.
///
/// The image URLs are short-lived signed URLs; reload the album once
/// [EventHostPhotoAlbum.urlsExpireAt] has passed.
@immutable
class EventHostPhoto {
  const EventHostPhoto({
    required this.photoId,
    required this.thumbnailUrl,
    required this.displayUrl,
    required this.width,
    required this.height,
    required this.uploadedByUid,
    required this.createdAt,
    this.fromGuest = false,
    this.mine = false,
    this.held = false,
    this.heldReason,
  });

  factory EventHostPhoto.fromMap(Map<Object?, Object?> map) => EventHostPhoto(
    photoId: _string(map, 'photoId'),
    thumbnailUrl: _string(map, 'thumbnailUrl'),
    displayUrl: _string(map, 'displayUrl'),
    width: _int(map, 'width'),
    height: _int(map, 'height'),
    uploadedByUid: _string(map, 'uploadedByUid'),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      _int(map, 'createdAtMillis'),
    ),
    fromGuest: map['addedBy'] == 'guest',
    mine: map['mine'] == true,
    held: map['status'] == 'held',
    heldReason: EventPhotoHeldReason.values.asNameMap()[map['heldReason']],
  );

  final String photoId;
  final String thumbnailUrl;
  final String displayUrl;
  final int width;
  final int height;
  final String uploadedByUid;
  final DateTime createdAt;

  /// A guest added it, not the host team.
  final bool fromGuest;

  /// The viewer added it.
  final bool mine;

  /// Only the host team and whoever added it see it until the host shows it.
  final bool held;

  /// Set only for the host team.
  final EventPhotoHeldReason? heldReason;

  double get aspectRatio => height <= 0 ? 1 : width / height;

  @override
  bool operator ==(Object other) =>
      other is EventHostPhoto &&
      other.photoId == photoId &&
      other.thumbnailUrl == thumbnailUrl &&
      other.displayUrl == displayUrl &&
      other.width == width &&
      other.height == height &&
      other.uploadedByUid == uploadedByUid &&
      other.createdAt == createdAt &&
      other.fromGuest == fromGuest &&
      other.mine == mine &&
      other.held == held &&
      other.heldReason == heldReason;

  @override
  int get hashCode => Object.hash(
    photoId,
    thumbnailUrl,
    displayUrl,
    width,
    height,
    uploadedByUid,
    createdAt,
    fromGuest,
    mine,
    held,
    heldReason,
  );
}

/// The photos an event's host team and guests shared, newest first.
@immutable
class EventHostPhotoAlbum {
  const EventHostPhotoAlbum({
    required this.eventId,
    required this.organizerName,
    required this.access,
    required this.maxPhotos,
    required this.photos,
    required this.urlsExpireAt,
    this.open = false,
    this.guestPhotos = false,
  });

  factory EventHostPhotoAlbum.fromMap(Map<Object?, Object?> map) {
    final rawPhotos = map['photos'];
    if (rawPhotos is! List<Object?>) {
      throw const FormatException('Invalid host photos payload.');
    }
    final organizerName = map['organizerName'];
    return EventHostPhotoAlbum(
      eventId: _string(map, 'eventId'),
      organizerName: organizerName is String && organizerName.isNotEmpty
          ? organizerName
          : null,
      access: EventHostPhotoAccess.values.byName(_string(map, 'access')),
      maxPhotos: _int(map, 'maxPhotos'),
      photos: [
        for (final photo in rawPhotos) EventHostPhoto.fromMap(_map(photo)),
      ],
      urlsExpireAt: DateTime.fromMillisecondsSinceEpoch(
        _int(map, 'urlsExpireAtMillis'),
      ),
      open: map['canAdd'] == true,
      guestPhotos: map['guestPhotos'] == true,
    );
  }

  final String eventId;
  final String? organizerName;
  final EventHostPhotoAccess access;

  /// The most photos the host team, or this guest, can add.
  final int maxPhotos;
  final List<EventHostPhoto> photos;
  final DateTime? urlsExpireAt;

  /// Whether the viewer could add a photo when the album loaded.
  final bool open;

  /// Whether the host lets guests add photos.
  final bool guestPhotos;

  bool get canManage => access == EventHostPhotoAccess.host;

  /// How many of [maxPhotos] are used. The host team shares one allowance;
  /// each guest has their own.
  int get used =>
      photos.where((photo) => canManage ? !photo.fromGuest : photo.mine).length;
  int get remainingSlots => (maxPhotos - used).clamp(0, maxPhotos).toInt();

  EventHostPhotoAlbum copyWith({List<EventHostPhoto>? photos}) =>
      EventHostPhotoAlbum(
        eventId: eventId,
        organizerName: organizerName,
        access: access,
        maxPhotos: maxPhotos,
        photos: photos ?? this.photos,
        urlsExpireAt: urlsExpireAt,
        open: open,
        guestPhotos: guestPhotos,
      );
}

/// Telling the guests who came that the photos are ready.
@immutable
class EventPhotosReadyNotice {
  const EventPhotosReadyNotice({
    required this.available,
    this.newlyTold = 0,
    this.toldAt,
  });

  factory EventPhotosReadyNotice.fromMap(Map<Object?, Object?> map) {
    final toldAt = map['toldAtMillis'];
    return EventPhotosReadyNotice(
      available: map['available'] == true,
      newlyTold: _int(map, 'newlyTold'),
      toldAt: toldAt is num
          ? DateTime.fromMillisecondsSinceEpoch(toldAt.toInt())
          : null,
    );
  }

  /// Whether messages to guests are on for this event.
  final bool available;

  /// Guests this send reached for the first time.
  final int newlyTold;
  final DateTime? toldAt;
}

Map<Object?, Object?> _map(Object? value) {
  if (value is Map<Object?, Object?>) return value;
  throw const FormatException('Invalid host photo payload.');
}

String _string(Map<Object?, Object?> map, String key) {
  final value = map[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Invalid host photo field "$key".');
}

int _int(Map<Object?, Object?> map, String key) {
  final value = map[key];
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) return value.toInt();
  throw FormatException('Invalid host photo field "$key".');
}
