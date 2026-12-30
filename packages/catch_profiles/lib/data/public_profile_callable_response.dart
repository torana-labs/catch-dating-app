import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:catch_profiles/domain/public_profile.dart';

List<PublicProfile> publicProfilesFromCallableResponse(
  Object? data, {
  required String callableName,
}) {
  if (data case final Map<Object?, Object?> map) {
    final profiles = map['profiles'];
    if (profiles is List<Object?>) {
      return profiles
          .map((raw) {
            if (raw is! Map<Object?, Object?>) {
              throw StateError('$callableName response was malformed.');
            }
            return PublicProfile.fromJson(_publicProfileJson(raw));
          })
          .toList(growable: false);
    }
  }

  throw StateError('$callableName response was malformed.');
}

Map<String, dynamic> _publicProfileJson(Map<Object?, Object?> raw) {
  final profile = Map<String, dynamic>.from(raw);
  final photos = profile['profilePhotos'];
  if (photos is List<Object?>) {
    profile['profilePhotos'] = photos
        .map((photo) {
          if (photo is! Map<Object?, Object?>) return photo;
          final normalized = Map<String, dynamic>.from(photo);
          normalized['createdAt'] = nullableDateTimeFromFirestoreValue(
            normalized['createdAt'],
          );
          normalized['updatedAt'] = nullableDateTimeFromFirestoreValue(
            normalized['updatedAt'],
          );

          final moderation = normalized['moderation'];
          if (moderation is Map<Object?, Object?>) {
            final normalizedModeration = Map<String, dynamic>.from(moderation);
            normalizedModeration['reviewedAt'] =
                nullableDateTimeFromFirestoreValue(
                  normalizedModeration['reviewedAt'],
                );
            normalized['moderation'] = normalizedModeration;
          }

          return normalized;
        })
        .toList(growable: false);
  }
  return profile;
}
