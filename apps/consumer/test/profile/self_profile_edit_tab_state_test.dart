import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_consumer_app/profile/self_profile_photo_intent_factory.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/photo_uploads.dart';
import 'package:flutter_test/flutter_test.dart';

const PhotoUploadState _idleUploadState = PhotoUploadState();

void main() {
  test('SelfProfileEditTabState maps photo grid delete and loading state', () {
    final user = buildUser(
      photoUrls: List.generate(
        minimumProfilePhotoCount + 1,
        (index) => 'https://example.com/photo_$index.jpg',
      ),
    );

    final state = SelfProfileEditTabState.fromProfile(
      user: user,
      uploadState: photosUploadingAt({2}),
    );

    expect(
      state.photoGrid.profilePhotos,
      hasLength(minimumProfilePhotoCount + 1),
    );
    expect(state.photoGrid.loadingIndices, {2});
    expect(state.photoGrid.canDeletePhotos, isTrue);
  });

  test('SelfProfileEditTabState disables delete at minimum photo count', () {
    final user = buildUser(
      photoUrls: List.generate(
        minimumProfilePhotoCount,
        (index) => 'https://example.com/photo_$index.jpg',
      ),
    );

    final state = SelfProfileEditTabState.fromProfile(
      user: user,
      uploadState: _idleUploadState,
    );

    expect(state.photoGrid.canDeletePhotos, isFalse);
  });

  test('SelfProfileEditTabState derives prompt slots and available ids', () {
    final usedPrompt = profilePromptDefinition('afterEvent');
    final user = buildUser(
      profilePrompts: [
        profilePromptAnswerFor(
          definition: profilePromptDefinition(profilePromptPerfectEventId),
          answer: 'Here for the event.',
        ),
        profilePromptAnswerFor(
          definition: usedPrompt,
          answer: 'Post-run coffee.',
        ),
      ],
    );

    final state = SelfProfileEditTabState.fromProfile(
      user: user,
      uploadState: _idleUploadState,
    );

    expect(state.completedPromptCount, 2);
    expect(state.promptSlots, hasLength(maxProfilePromptAnswers));
    expect(state.promptSlots[0].promptId, profilePromptPerfectEventId);
    expect(state.promptSlots[0].isNew, isFalse);
    expect(state.promptSlots[1].promptId, usedPrompt.id);
    expect(state.promptSlots[1].isNew, isFalse);
    expect(state.promptSlots[2].isNew, isTrue);
    expect(
      state.promptSlots[2].availablePromptIds,
      isNot(contains(profilePromptPerfectEventId)),
    );
    expect(
      state.promptSlots[2].availablePromptIds,
      isNot(contains(usedPrompt.id)),
    );
  });

  test(
    'SelfProfilePhotoIntentFactory resolves editor and mutation intents',
    () {
      const controller = SelfProfilePhotoIntentFactory();
      final state = SelfProfileEditTabState.fromProfile(
        user: buildUser(
          photoUrls: [
            'https://example.com/photo_0.jpg',
            'https://example.com/photo_1.jpg',
            'https://example.com/photo_2.jpg',
          ],
        ),
        uploadState: _idleUploadState,
      );

      final existingPhoto = controller.editorRequest(
        state: state.photoGrid,
        index: 1,
      );
      final emptySlot = controller.editorRequest(
        state: state.photoGrid,
        index: 5,
      );
      final reorder = controller.reorderIntent(fromIndex: 2, toIndex: 0);

      expect(existingPhoto.index, 1);
      expect(existingPhoto.photo?.url, 'https://example.com/photo_1.jpg');
      expect(existingPhoto.canDelete, isTrue);
      expect(emptySlot.index, 5);
      expect(emptySlot.photo, isNull);
      expect(emptySlot.canDelete, isTrue);
      expect(reorder.fromIndex, 2);
      expect(reorder.toIndex, 0);
    },
  );
}
