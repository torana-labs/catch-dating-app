import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';

/// A profile of the usual shape, for the grey shapes while the real one loads.
const sampleSelfProfile = UserProfile(
  uid: '',
  name: CatchSkeleton.samplePersonName,
  phoneNumber: '',
  profileComplete: false,
  city: CatchSkeleton.sampleLocationText,
);

enum SelfProfileRouteStatus { loading, error, unavailable, ready }

enum SelfProfileRetryIntent { reloadProfile }

class SelfProfileScreenState {
  const SelfProfileScreenState({
    required this.status,
    required this.uploadState,
    this.error,
    this.user,
    this.previewProfile,
    this.retryIntent,
  });

  factory SelfProfileScreenState.fromAsync({
    required CatchAsyncState<UserProfile?> profileState,
    required DateTime today,
    required PhotoUploadState uploadState,
  }) {
    // Own-account routes render during profile reloads, including account
    // changes. Never render or edit retained profile data across that boundary.
    switch (profileState.phase) {
      case CatchAsyncPhase.initialLoading:
      case CatchAsyncPhase.retrying:
      case CatchAsyncPhase.refreshing:
        return SelfProfileScreenState(
          status: SelfProfileRouteStatus.loading,
          uploadState: uploadState,
        );
      case CatchAsyncPhase.staleDataWithError:
      case CatchAsyncPhase.terminalError:
        return SelfProfileScreenState(
          status: SelfProfileRouteStatus.error,
          error: profileState.error,
          uploadState: uploadState,
          retryIntent: SelfProfileRetryIntent.reloadProfile,
        );
      case CatchAsyncPhase.data:
        final value = profileState.value;
        return value == null ||
                value.dateOfBirth == null ||
                value.gender == null
            ? SelfProfileScreenState(
                status: SelfProfileRouteStatus.unavailable,
                uploadState: uploadState,
              )
            : SelfProfileScreenState(
                status: SelfProfileRouteStatus.ready,
                user: value,
                previewProfile: publicProfileFromUserProfile(
                  value,
                  today: today,
                ),
                uploadState: uploadState,
              );
    }
  }

  final SelfProfileRouteStatus status;
  final Object? error;
  final UserProfile? user;
  final PublicProfile? previewProfile;
  final PhotoUploadState uploadState;
  final SelfProfileRetryIntent? retryIntent;
}
