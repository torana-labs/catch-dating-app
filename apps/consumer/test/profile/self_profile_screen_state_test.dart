import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/photo_uploads.dart';
import 'package:flutter_test/flutter_test.dart';

const PhotoUploadState _idleUploadState = PhotoUploadState();
final _today = DateTime(2026, 6, 24);

void main() {
  test('retained profile data is hidden during reload and refresh errors', () {
    final user = buildUser();
    for (final asyncState in [
      CatchAsyncState.refreshing(user),
      CatchAsyncState.staleData(user, StateError('failed')),
    ]) {
      final state = SelfProfileScreenState.fromAsync(
        profileState: asyncState,
        today: _today,
        uploadState: _idleUploadState,
      );
      expect(state.status, isNot(SelfProfileRouteStatus.ready));
      expect(state.user, isNull);
      expect(state.previewProfile, isNull);
    }
  });

  test('SelfProfileScreenState maps loading profile state', () {
    final state = SelfProfileScreenState.fromAsync(
      profileState: const CatchAsyncState.loading(),
      today: _today,
      uploadState: _idleUploadState,
    );

    expect(state.status, SelfProfileRouteStatus.loading);
    expect(state.user, isNull);
    expect(state.previewProfile, isNull);
    expect(state.retryIntent, isNull);
  });

  test('SelfProfileScreenState maps profile errors to retry intent', () {
    final error = StateError('profile failed');

    final state = SelfProfileScreenState.fromAsync(
      profileState: CatchAsyncState.error(error),
      today: _today,
      uploadState: _idleUploadState,
    );

    expect(state.status, SelfProfileRouteStatus.error);
    expect(state.error, same(error));
    expect(state.retryIntent, SelfProfileRetryIntent.reloadProfile);
  });

  test(
    'SelfProfileScreenState maps null profile to unavailable route state',
    () {
      final state = SelfProfileScreenState.fromAsync(
        profileState: const CatchAsyncState.data(null),
        today: _today,
        uploadState: _idleUploadState,
      );

      expect(state.status, SelfProfileRouteStatus.unavailable);
      expect(state.user, isNull);
      expect(state.previewProfile, isNull);
    },
  );

  test('SelfProfileScreenState projects a ready profile and its uploads', () {
    final user = buildUser(
      name: 'Suvrat Garg',
      email: 'suvrat@example.com',
    ).copyWith(displayName: 'S.');
    final uploadError = StateError('upload failed');
    final uploadState = photosUploadingAt({1}, error: uploadError);

    final state = SelfProfileScreenState.fromAsync(
      profileState: CatchAsyncState.data(user),
      today: _today,
      uploadState: uploadState,
    );

    expect(state.status, SelfProfileRouteStatus.ready);
    expect(state.user, same(user));
    expect(state.previewProfile?.uid, user.uid);
    expect(state.previewProfile?.name, 'S.');
    expect(state.uploadState.uploadError, same(uploadError));
    expect(state.uploadState.loadingIndices, {1});
  });
}
