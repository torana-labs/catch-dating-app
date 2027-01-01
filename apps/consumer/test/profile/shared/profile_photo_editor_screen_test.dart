import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/profile/shared/profile_photo_editor_screen.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/profile_photo.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('picks the photo prompt from a list and saves with the page', (
    tester,
  ) async {
    final profile = ProfileSurfaceFixtures.viewer;
    final photos = profile.effectiveProfilePhotos;
    final currentPrompt = photos.first.prompt!;
    final usedPrompt = photos[1].prompt!;
    final otherPrompt = photoPromptCatalog.firstWhere(
      (definition) =>
          !photos.any((photo) => photo.prompt?.promptId == definition.id),
    );
    final repository = _PhotoEditorProfileRepository(profile);

    await _pumpEditor(
      tester,
      repository: repository,
      profile: profile,
      photo: photos.first,
    );

    expect(find.byType(CatchTopBar), findsOneWidget);
    final field = find.byKey(const ValueKey('profile-photo-prompt-field'));
    Finder inField(String text) =>
        find.descendant(of: field, matching: find.text(text));
    Finder inList(String text) =>
        find.descendant(of: find.byType(CatchSheet), matching: find.text(text));
    expect(inField(currentPrompt.displayPrompt), findsOneWidget);

    await tester.ensureVisible(field);
    await tester.tap(inField(currentPrompt.displayPrompt));
    await _pumpFieldMotion(tester);
    expect(inList(currentPrompt.displayPrompt), findsOneWidget);
    expect(inList(usedPrompt.displayPrompt), findsNothing);

    await tester.tap(inList(otherPrompt.title));
    await _pumpFieldMotion(tester);
    expect(inField(otherPrompt.title), findsOneWidget);
    expect(repository.updatedProfilePhotos, isEmpty);

    await tester.tap(
      find.descendant(of: field, matching: find.byType(IconButton)),
    );
    await tester.pump();
    expect(inField('No prompt'), findsOneWidget);

    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pump();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
    expect(repository.updatedProfilePhotos.single.first.prompt, isNull);
  });

  testWidgets('preserves an unchanged unknown prompt and its caption on save', (
    tester,
  ) async {
    final original = ProfileSurfaceFixtures.viewer;
    final photos = original.effectiveProfilePhotos;
    const legacyPrompt = PhotoPromptAnswer(
      photoIndex: 0,
      promptId: 'legacy-photo-prompt',
      prompt: 'A legacy photo prompt',
      caption: 'Keep this existing caption.',
    );
    final legacyPhoto = photos.first.copyWith(prompt: legacyPrompt);
    final profile = original.copyWith(
      profilePhotos: [legacyPhoto, ...photos.skip(1)],
    );
    final repository = _PhotoEditorProfileRepository(profile);

    await _pumpEditor(
      tester,
      repository: repository,
      profile: profile,
      photo: legacyPhoto,
    );

    expect(find.text('A legacy photo prompt'), findsOneWidget);
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pump();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));

    final savedPrompt = repository.updatedProfilePhotos.single.first.prompt;
    expect(savedPrompt?.promptId, 'legacy-photo-prompt');
    expect(savedPrompt?.prompt, 'A legacy photo prompt');
    expect(savedPrompt?.caption, 'Keep this existing caption.');
  });

  testWidgets('the prompt list stays closed while the photo saves', (
    tester,
  ) async {
    final profile = ProfileSurfaceFixtures.viewer;
    final repository = _PhotoEditorProfileRepository(profile)
      ..saving = Completer<void>();
    await _pumpEditor(
      tester,
      repository: repository,
      profile: profile,
      photo: profile.effectiveProfilePhotos.first,
    );
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pump();

    final field = find.byKey(const ValueKey('profile-photo-prompt-field'));
    await tester.ensureVisible(field);
    await tester.tapAt(tester.getCenter(field));
    await _pumpFieldMotion(tester);
    expect(find.byType(CatchSheet), findsNothing);

    repository.saving!.complete();
    await _pumpFieldMotion(tester);
  });
}

Future<void> _pumpEditor(
  WidgetTester tester, {
  required _PhotoEditorProfileRepository repository,
  required UserProfile profile,
  required ProfilePhoto photo,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value(profile.uid)),
      watchUserProfileProvider.overrideWith((ref) => Stream.value(profile)),
      userProfileRepositoryProvider.overrideWith((ref) => repository),
    ],
  );
  addTearDown(container.dispose);
  final uidSubscription = container.listen(
    uidProvider,
    (_, _) {},
    fireImmediately: true,
  );
  addTearDown(uidSubscription.close);
  await container.pump();

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: ProfilePhotoEditorScreen(
          index: photo.position,
          photo: photo,
          canDelete: true,
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpFieldMotion(WidgetTester tester) async {
  await tester.pump();
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
}

class _PhotoEditorProfileRepository extends Fake
    implements UserProfileRepository {
  _PhotoEditorProfileRepository(this.currentProfile);

  UserProfile currentProfile;
  final updatedProfilePhotos = <List<ProfilePhoto>>[];
  Completer<void>? saving;

  @override
  Future<UserProfile?> fetchUserProfile({required String? uid}) async =>
      currentProfile;

  @override
  Future<void> updateProfilePhotos({
    required String uid,
    required List<ProfilePhoto> profilePhotos,
  }) async {
    await saving?.future;
    final copied = normalizeProfilePhotos(profilePhotos);
    updatedProfilePhotos.add(copied);
    currentProfile = currentProfile.copyWith(profilePhotos: copied);
  }
}
