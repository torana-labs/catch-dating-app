import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/profile_photo.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingPhotosState {
  OnboardingPhotosState({
    required List<ProfilePhoto> profilePhotos,
    required Set<int> loadingIndices,
    this.uploadError,
  }) : profilePhotos = List<ProfilePhoto>.unmodifiable(profilePhotos),
       loadingIndices = Set<int>.unmodifiable(loadingIndices);

  factory OnboardingPhotosState.from({
    required List<ProfilePhoto> profilePhotos,
    required Set<int> loadingIndices,
    Object? uploadError,
  }) {
    return OnboardingPhotosState(
      profilePhotos: profilePhotos,
      loadingIndices: loadingIndices,
      uploadError: uploadError,
    );
  }

  final List<ProfilePhoto> profilePhotos;
  final Set<int> loadingIndices;

  /// Why the last photo was not saved.
  final Object? uploadError;

  int get photoCount => profilePhotos.length;

  int get uploadingCount => loadingIndices.length;

  bool get canContinue =>
      photoCount >= minimumProfilePhotoCount && loadingIndices.isEmpty;

  bool get canDeletePhotos => photoCount > minimumProfilePhotoCount;

  String? continueHint(AppLocalizations l10n) {
    if (uploadingCount > 0) {
      return l10n.onboardingPhotosPageStateVisiblecopyFinishUploadingYourPhotos;
    }

    final remainingPhotos = minimumProfilePhotoCount - photoCount;
    if (remainingPhotos > 0) {
      final label = photoCount == 0
          ? l10n.onboardingPhotosStart(count: remainingPhotos)
          : remainingPhotos == 1
          ? l10n.onboardingPhotosPageStateLabel1MorePhoto
          : l10n.onboardingPhotosPageStateLabelRemainingphotosMorePhotos(
              remainingPhotos: remainingPhotos,
            );
      return l10n.onboardingPhotosPageStateVisiblecopyAddLabelToContinue(
        label: label,
      );
    }

    return null;
  }

  OnboardingPhotoSlotIntent slotIntent(int index) {
    return OnboardingPhotoSlotIntent(
      index: index,
      photo: index < profilePhotos.length ? profilePhotos[index] : null,
      canDelete: canDeletePhotos,
    );
  }
}

class OnboardingPhotoSlotIntent {
  const OnboardingPhotoSlotIntent({
    required this.index,
    required this.photo,
    required this.canDelete,
  });

  final int index;
  final ProfilePhoto? photo;
  final bool canDelete;
}

class OnboardingPhotosCallbacks {
  const OnboardingPhotosCallbacks({
    required this.onContinue,
    required this.onLater,
    required this.onSlotTapped,
    required this.onReorderPhoto,
  });

  final VoidCallback? onContinue;

  /// Leaves without photos: nothing but staying in touch needs them.
  final VoidCallback onLater;
  final void Function(OnboardingPhotoSlotIntent intent) onSlotTapped;
  final void Function(int fromIndex, int toIndex) onReorderPhoto;
}
