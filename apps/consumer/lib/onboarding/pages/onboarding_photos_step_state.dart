import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/profile_photo.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingPhotosState {
  OnboardingPhotosState({
    required List<ProfilePhoto> profilePhotos,
    required Set<int> loadingIndices,
    required this.profileCompletionOnly,
    this.hasCompletionReason = false,
  }) : profilePhotos = List<ProfilePhoto>.unmodifiable(profilePhotos),
       loadingIndices = Set<int>.unmodifiable(loadingIndices);

  factory OnboardingPhotosState.from({
    required List<ProfilePhoto> profilePhotos,
    required Set<int> loadingIndices,
    required bool profileCompletionOnly,
    bool hasCompletionReason = false,
  }) {
    return OnboardingPhotosState(
      profilePhotos: profilePhotos,
      loadingIndices: loadingIndices,
      profileCompletionOnly: profileCompletionOnly,
      hasCompletionReason: hasCompletionReason,
    );
  }

  final List<ProfilePhoto> profilePhotos;
  final Set<int> loadingIndices;
  final bool profileCompletionOnly;

  /// Whether the header already says what the photos are for.
  final bool hasCompletionReason;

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
      final label = remainingPhotos == 1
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

  /// What the photos are for, or null where the header says it.
  String? supportingCopy(AppLocalizations l10n) => hasCompletionReason
      ? null
      : profileCompletionOnly
      ? l10n.onboardingPhotosPageStateVisiblecopyThisOnlyGatesCatches
      : l10n.onboardingPhotosPageStateVisiblecopyRunningPhotosBoostCatches;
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
    required this.onSlotTapped,
    required this.onReorderPhoto,
  });

  final VoidCallback? onContinue;
  final void Function(OnboardingPhotoSlotIntent intent) onSlotTapped;
  final void Function(int fromIndex, int toIndex) onReorderPhoto;
}
