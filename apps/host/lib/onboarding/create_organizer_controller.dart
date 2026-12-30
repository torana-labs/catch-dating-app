import 'dart:typed_data';

import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/organizer_signup_source.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'create_organizer_controller.g.dart';

class PickedOrganizerImage {
  const PickedOrganizerImage({required this.image, required this.bytes});

  final XFile image;
  final Uint8List bytes;
}

class PickedOrganizerProfileImage extends PickedOrganizerImage {
  const PickedOrganizerProfileImage({
    required super.image,
    required super.bytes,
  });
}

/// The organizer that was created, and whether the logo picked for it is on
/// it. A logo that fails leaves the organizer as it is, to add from its page.
typedef CreatedOrganizer = ({String organizerId, bool logoMissing});

/// **Pattern A: Action controller + static Mutations**
///
/// Handles create and edit club submission. [submitMutation] tracks the
/// lifecycle of the async submit operation. The UI watches
/// `ref.watch(createOrganizerControllerProvider.submitMutation)`.
@riverpod
class CreateOrganizerController extends _$CreateOrganizerController {
  static final submitMutation = Mutation<void>();

  Future<CreatedOrganizer>? _submitInFlight;

  @override
  void build() {}

  Future<PickedOrganizerProfileImage?> pickProfileImage({
    int imageQuality = 85,
  }) async {
    final image = await ref
        .read(imageUploadRepositoryProvider)
        .pickImage(
          purpose: ImageUploadPurpose.organizerProfileImage,
          imageQuality: imageQuality,
        );
    if (image == null) {
      return null;
    }

    return PickedOrganizerProfileImage(
      image: image,
      bytes: await image.readAsBytes(),
    );
  }

  /// Creates the organizer, then puts its logo on it.
  Future<CreatedOrganizer> submit({
    required String name,
    required String location,
    required String area,
    required String description,
    OrganizerType organizerType = OrganizerType.club,
    String? instagramHandle,
    String? phoneNumber,
    String? email,
    OrganizerHostDefaults hostDefaults = const OrganizerHostDefaults(),
    XFile? profileImage,
    OrganizerSignupSource? signupSource,
  }) {
    final existingRequest = _submitInFlight;
    if (existingRequest != null) return existingRequest;

    late final Future<CreatedOrganizer> trackedRequest;
    trackedRequest =
        _submit(
          name: name,
          location: location,
          area: area,
          description: description,
          organizerType: organizerType,
          instagramHandle: instagramHandle,
          phoneNumber: phoneNumber,
          email: email,
          hostDefaults: hostDefaults,
          profileImage: profileImage,
          signupSource: signupSource,
        ).whenComplete(() {
          if (identical(_submitInFlight, trackedRequest)) {
            _submitInFlight = null;
          }
        });
    _submitInFlight = trackedRequest;
    return trackedRequest;
  }

  Future<CreatedOrganizer> _submit({
    required String name,
    required String location,
    required String area,
    required String description,
    required OrganizerType organizerType,
    required String? instagramHandle,
    required String? phoneNumber,
    required String? email,
    required OrganizerHostDefaults hostDefaults,
    required XFile? profileImage,
    required OrganizerSignupSource? signupSource,
  }) async {
    final uid = requireSignedInUid(ref, action: 'create an organizer');

    // Read before the first await: the provider may be gone after it.
    final organizersRepo = ref.read(organizersRepositoryProvider);
    final uploads = profileImage == null
        ? null
        : ref.read(imageUploadRepositoryProvider);
    final logError = ref.read(errorLoggerProvider);
    final reservedOrganizerId = profileImage != null
        ? organizersRepo.generateId()
        : null;
    final reportCreated = ref
        .read(appAnalyticsProvider)
        .hostEventCompletion(AnalyticsEvents.hostOrganizerCreated);
    final createdOrganizerId = await organizersRepo.createOrganizer(
      organizerId: reservedOrganizerId,
      name: name,
      description: description,
      location: location,
      area: area,
      organizerType: organizerType,
      instagramHandle: instagramHandle,
      phoneNumber: phoneNumber,
      email: email,
      hostDefaults: hostDefaults,
      signupSource: signupSource,
    );

    reportCreated();
    if (profileImage == null || uploads == null) {
      return (organizerId: createdOrganizerId, logoMissing: false);
    }
    String? logoStoragePath;
    try {
      final upload = await uploads.uploadOrganizerLogo(
        uid: uid,
        organizerId: createdOrganizerId,
        image: profileImage,
      );
      logoStoragePath = upload.storagePath;
      final logoPhoto = UploadedPhoto.fromUpload(
        url: upload.url,
        storagePath: upload.storagePath,
        position: 0,
      );
      await organizersRepo.updateOrganizer(
        organizerId: createdOrganizerId,
        patch: UpdateOrganizerPatch(
          profileImageUrl: logoPhoto.url,
          logoPhoto: logoPhoto,
        ),
      );
      return (organizerId: createdOrganizerId, logoMissing: false);
    } on Object catch (error, stackTrace) {
      // The organizer exists: failing here would ask the host to create it
      // again. The caller says the logo is missing.
      logAppError(
        error,
        stackTrace: stackTrace,
        context: const AppErrorContext(
          operation: AppOperation.ui,
          action: 'add the logo to a new organizer',
          resource: 'organizers',
        ),
        logError: logError,
      );
      if (logoStoragePath != null) {
        try {
          await uploads.deleteByPath(logoStoragePath);
        } catch (_) {
          // Cleanup is best effort.
        }
      }
      return (organizerId: createdOrganizerId, logoMissing: true);
    }
  }
}
