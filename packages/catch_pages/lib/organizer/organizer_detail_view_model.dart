import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_detail_view_model.freezed.dart';
part 'organizer_detail_view_model.g.dart';

@freezed
abstract class OrganizerDetailViewModel with _$OrganizerDetailViewModel {
  const factory OrganizerDetailViewModel({
    /// What every reader sees: the record the website draws from.
    required OrganizerPage page,

    /// Who runs it and how to reach them, which the record leaves out; null
    /// when it could not be read.
    required Organizer? organizer,
    required bool isHost,
    required bool isMember,
    required List<PageEvent> upcomingEvents,
    required UserProfile? userProfile,
    required String? uid,
    required bool isAuthenticated,
  }) = _OrganizerDetailViewModel;
}

/// **Pattern D: View-model provider**
///
/// Combines the organizer's page record with what depends on the reader: who
/// they are, whether they follow, and whether they run it.
///
/// A guest reads the published page. The Host app opens the same screen as a
/// preview and reads the page as publishing now would build it, so a draft
/// shows there before anyone else can see it.
// provider-graph: high-fan-out:organizerDetailViewModelProvider accepted -- One organizer page read: the page record, the organizer behind it, the viewer's identity, profile and follow, and the screen clock that decides which events are still to come, so a capture or test can fix the time.
@riverpod
AsyncValue<OrganizerDetailViewModel?> organizerDetailViewModel(
  Ref ref,
  String organizerId,
) {
  final organizerAsync = ref.watch(watchOrganizerProvider(organizerId));
  final userProfileAsync = ref.watch(watchUserProfileProvider);
  final uidAsync = ref.watch(uidProvider);
  final organizerState = catchAsyncStateFromAsyncValue(organizerAsync);
  final userProfileState = catchAsyncStateFromAsyncValue(userProfileAsync);
  final uid = catchAsyncStateFromAsyncValue(uidAsync).value;
  final ownsIt = uid != null && organizerState.value?.isHostedBy(uid) == true;
  final AsyncValue<OrganizerPage?> pageAsync = !AppConfig.appRole.isHost
      ? ref.watch(watchOrganizerPageProvider(organizerId))
      : ownsIt
      ? ref.watch(organizerPagePreviewProvider(organizerId))
      : const AsyncData(null);
  final membershipAsync = uid == null
      ? const AsyncData<OrganizerFollow?>(null)
      : ref.watch(watchOrganizerFollowProvider(organizerId, uid));

  // Log errors from secondary (non-blocking) providers so they don't
  // silently disappear when discarded while building
  // buildOrganizerDetailViewModel.
  if (organizerState.hasError) {
    ref
        .read(errorLoggerProvider)
        .logError(
          organizerState.error!,
          organizerState.stackTrace,
          reason: 'Failed to load who runs organizer $organizerId',
        );
  }
  if (userProfileState.hasError) {
    ref
        .read(errorLoggerProvider)
        .logError(
          userProfileState.error!,
          userProfileState.stackTrace,
          reason: 'Failed to load user profile in club detail',
        );
  }

  return buildOrganizerDetailViewModel(
    pageAsync: pageAsync,
    organizerAsync: organizerAsync,
    userProfileAsync: userProfileAsync,
    uidAsync: uidAsync,
    membershipAsync: membershipAsync,
    appRole: AppConfig.appRole,
    now: ref.watch(appClockProvider).now(),
  );
}

AsyncValue<OrganizerDetailViewModel?> buildOrganizerDetailViewModel({
  required AsyncValue<OrganizerPage?> pageAsync,
  required AsyncValue<Organizer?> organizerAsync,
  required AsyncValue<UserProfile?> userProfileAsync,
  required AsyncValue<String?> uidAsync,
  required AsyncValue<OrganizerFollow?> membershipAsync,
  AppRole appRole = AppRole.consumer,
  DateTime? now,
}) {
  final page = catchAsyncStateFromAsyncValue(pageAsync);
  final organizer = catchAsyncStateFromAsyncValue(organizerAsync);
  final userProfile = catchAsyncStateFromAsyncValue(userProfileAsync);
  final uid = catchAsyncStateFromAsyncValue(uidAsync);
  final membership = catchAsyncStateFromAsyncValue(membershipAsync);
  final uidValue = uid.value;
  final isAuthenticated = uidValue != null;

  // The organizer behind the page only adds to it, so it holds the page back
  // while it loads and never when it fails.
  if (page.isLoading || organizer.isLoading || uid.isLoading) {
    return const AsyncLoading();
  }
  if (uid.hasError) {
    return AsyncError(uid.error!, uid.stackTrace ?? StackTrace.current);
  }
  final organizerValue = organizer.value;
  final isHost =
      uidValue != null && organizerValue?.isHostedBy(uidValue) == true;
  if (appRole.isHost && organizer.hasError) {
    // Without it the Host app cannot tell whose page this is.
    return AsyncError(
      organizer.error!,
      organizer.stackTrace ?? StackTrace.current,
    );
  }
  if (appRole.isHost && !isHost) return const AsyncData(null);
  // The rules refuse a page that is gone or taken down, also one that was open.
  if (pageAsync.error case final error? when isPermissionDenied(error)) {
    return const AsyncData(null);
  }
  if (page.hasError) {
    return AsyncError(page.error!, page.stackTrace ?? StackTrace.current);
  }
  final pageValue = page.value;
  if (pageValue == null) return const AsyncData(null);
  // Membership only controls the consumer join/leave dock. An organizer owner
  // must not lose access to their own page when that unrelated edge is loading
  // or unavailable.
  if (isAuthenticated && !isHost && membership.isLoading) {
    return const AsyncLoading();
  }
  if (isAuthenticated && !isHost && membership.hasError) {
    return AsyncError(
      membership.error!,
      membership.stackTrace ?? StackTrace.current,
    );
  }

  return AsyncData(
    OrganizerDetailViewModel(
      page: pageValue,
      organizer: organizerValue,
      isHost: isHost,
      isMember:
          isAuthenticated &&
          membership.value?.status == OrganizerFollowStatus.active,
      upcomingEvents: pageValue.comingUpAt(now ?? DateTime.now()),
      userProfile: isAuthenticated ? userProfile.value : null,
      uid: uidValue,
      isAuthenticated: isAuthenticated,
    ),
  );
}
