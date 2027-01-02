import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/profile_photo.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';

class SelfProfileEditTabState {
  const SelfProfileEditTabState({
    required this.user,
    required this.photoGrid,
    required this.completedPromptCount,
    required this.promptSlots,
  });

  factory SelfProfileEditTabState.fromProfile({
    required UserProfile user,
    required PhotoUploadState uploadState,
  }) {
    final promptAnswers = normalizeProfilePromptAnswers(user.profilePrompts);
    return SelfProfileEditTabState(
      user: user,
      photoGrid: SelfProfilePhotoGridState.fromProfile(
        user: user,
        uploadState: uploadState,
      ),
      completedPromptCount: promptAnswers
          .where((prompt) => prompt.answer.trim().isNotEmpty)
          .length,
      promptSlots: List<SelfProfilePromptSlotState>.generate(
        maxProfilePromptAnswers,
        (index) {
          final answer = index < promptAnswers.length
              ? promptAnswers[index]
              : null;
          final usedPromptIds = {
            for (final prompt in promptAnswers)
              if (prompt.promptId != answer?.promptId) prompt.promptId,
          };
          final promptId =
              answer?.promptId ?? _offeredPromptId(index, usedPromptIds);
          return SelfProfilePromptSlotState(
            index: index,
            promptId: promptId,
            answer: answer,
            availablePromptIds: _availableProfilePromptIds(
              usedPromptIds: usedPromptIds,
              currentPromptId: promptId,
            ),
          );
        },
        growable: false,
      ),
    );
  }

  final UserProfile user;
  final SelfProfilePhotoGridState photoGrid;
  final int completedPromptCount;
  final List<SelfProfilePromptSlotState> promptSlots;
}

class SelfProfilePhotoGridState {
  const SelfProfilePhotoGridState({
    required this.profilePhotos,
    required this.loadingIndices,
    required this.canDeletePhotos,
    this.error,
  });

  factory SelfProfilePhotoGridState.fromProfile({
    required UserProfile user,
    required PhotoUploadState uploadState,
  }) {
    final profilePhotos = user.effectiveProfilePhotos;
    return SelfProfilePhotoGridState(
      profilePhotos: profilePhotos,
      loadingIndices: uploadState.loadingIndices,
      canDeletePhotos: profilePhotos.length > minimumProfilePhotoCount,
      error: uploadState.uploadError,
    );
  }

  final List<ProfilePhoto> profilePhotos;
  final Set<int> loadingIndices;
  final bool canDeletePhotos;

  /// Why the last upload, new order or removal did not save.
  final Object? error;
}

class SelfProfilePromptSlotState {
  const SelfProfilePromptSlotState({
    required this.index,
    required this.promptId,
    required this.answer,
    required this.availablePromptIds,
  });

  final int index;

  /// The question it asks: the saved one, or the one offered for a new prompt.
  final String promptId;
  final ProfilePromptAnswer? answer;
  final List<String> availablePromptIds;

  String get displayText => answer?.answer ?? '';

  /// Whether the profile has no such prompt yet.
  bool get isNew => answer == null;
}

/// The first question nobody answered yet, the usual one of its slot before
/// the others.
String _offeredPromptId(int index, Set<String> usedPromptIds) => [
  ?defaultProfilePromptIds.elementAtOrNull(index),
  for (final definition in profilePromptCatalog) definition.id,
].firstWhere((id) => !usedPromptIds.contains(id));

List<String> _availableProfilePromptIds({
  required Set<String> usedPromptIds,
  required String currentPromptId,
}) {
  final ids = <String>[
    if (!profilePromptCatalog.any(
      (definition) => definition.id == currentPromptId,
    ))
      currentPromptId,
    for (final definition in profilePromptCatalog)
      if (!usedPromptIds.contains(definition.id) ||
          definition.id == currentPromptId)
        definition.id,
  ];
  return ids.isNotEmpty ? ids : <String>[profilePromptCatalog.first.id];
}
