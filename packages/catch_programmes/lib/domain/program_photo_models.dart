/// Whether a program photo is shown in its album.
enum ProgramPhotoStatus { visible, hidden }

/// One function's album (or the photos filed under none).
class ProgramPhotoAlbum {
  const ProgramPhotoAlbum({
    required this.functionId,
    required this.name,
    required this.startsAt,
    required this.photoCount,
    required this.coverUrl,
  });

  /// Null for photos filed under no function.
  final String? functionId;
  final String? name;
  final DateTime? startsAt;
  final int photoCount;

  /// Signed for a few minutes.
  final String? coverUrl;
}

/// One program photo.
class ProgramPhoto {
  const ProgramPhoto({
    required this.photoId,
    required this.functionId,
    required this.caption,
    required this.status,
    required this.url,
    required this.revision,
  });

  final String photoId;
  final String? functionId;
  final String? caption;
  final ProgramPhotoStatus status;
  final String? url;
  final int revision;
}

/// A program's albums, one album's photos and the cover.
class ProgramPhotos {
  const ProgramPhotos({
    required this.programId,
    required this.functionId,
    required this.coverUrl,
    required this.albums,
    required this.photos,
  });

  final String programId;
  final String? functionId;
  final String? coverUrl;
  final List<ProgramPhotoAlbum> albums;
  final List<ProgramPhoto> photos;
}
