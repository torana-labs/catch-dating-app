// ignore_for_file: use_null_aware_elements

import 'package:catch_kernel/sentinels.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:catch_platform/media/uploaded_photo.dart';

/// Typed patch helper for the canonical `updateOrganizer` callable.
///
/// This remains handwritten because the schema generator cannot currently emit
/// patch helpers for array fields that contain embedded objects.
final class UpdateOrganizerPatch {
  UpdateOrganizerPatch({
    String? name,
    String? description,
    OrganizerType? organizerType,
    Object? location = unsetSentinel,
    String? area,
    String? hostName,
    Object? hostAvatarUrl = unsetSentinel,
    Object? imageUrl = unsetSentinel,
    Object? profileImageUrl = unsetSentinel,
    List<UploadedPhoto>? organizerPhotos,
    Object? logoPhoto = unsetSentinel,
    List<String>? tags,
    Object? instagramHandle = unsetSentinel,
    Object? phoneNumber = unsetSentinel,
    Object? email = unsetSentinel,
    OrganizerHostDefaults? hostDefaults,
    bool? publicListingEnabled,
    bool? womenLed,
  }) : _fields = {
         if (name != null) 'name': name,
         if (description != null) 'description': description,
         if (organizerType != null) 'organizerType': organizerType.name,
         if (!identical(location, unsetSentinel)) 'location': location,
         if (area != null) 'area': area,
         if (hostName != null) 'hostName': hostName,
         if (!identical(hostAvatarUrl, unsetSentinel))
           'hostAvatarUrl': hostAvatarUrl,
         if (!identical(imageUrl, unsetSentinel)) 'imageUrl': imageUrl,
         if (!identical(profileImageUrl, unsetSentinel))
           'profileImageUrl': profileImageUrl,
         if (organizerPhotos != null)
           'organizerPhotos': [
             for (final photo in organizerPhotos) photo.toJson(),
           ],
         if (!identical(logoPhoto, unsetSentinel))
           'logoPhoto': (logoPhoto as UploadedPhoto?)?.toJson(),
         if (tags != null) 'tags': tags,
         if (!identical(instagramHandle, unsetSentinel))
           'instagramHandle': instagramHandle,
         if (!identical(phoneNumber, unsetSentinel)) 'phoneNumber': phoneNumber,
         if (!identical(email, unsetSentinel)) 'email': email,
         if (hostDefaults != null) 'hostDefaults': hostDefaults.toJson(),
         if (publicListingEnabled != null)
           'publicListingEnabled': publicListingEnabled,
         if (womenLed != null) 'womenLed': womenLed,
       };

  /// Escape hatch for callers that compute the field key dynamically.
  /// Prefer the typed constructor for app presentation and repository code.
  UpdateOrganizerPatch.raw(Map<String, Object?> fields)
    : _fields = Map<String, Object?>.from(fields);

  final Map<String, Object?> _fields;

  bool get isEmpty => _fields.isEmpty;

  /// The fields as a callable carries them. A photo's times are Firestore
  /// Timestamps, which a callable cannot send, so every field is converted
  /// here, whichever constructor it came through.
  Map<String, Object?> toFieldsJson() => Map<String, Object?>.unmodifiable({
    for (final MapEntry(:key, :value) in _fields.entries)
      key: firestoreCallableJsonValue(value),
  });

  Map<String, Object?> toCallableJson({required String organizerId}) => {
    'organizerId': organizerId,
    'fields': toFieldsJson(),
  };
}
