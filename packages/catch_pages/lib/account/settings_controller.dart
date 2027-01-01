import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_pages/account/auth_session_controller.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_safety/data/safety_repository.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_controller.g.dart';

enum SettingsPreference {
  showInCrossPaths('prefsShowInCrossPaths'),
  crossPathsInvitations('prefsCrossPathsInvitations'),
  showOnMap('prefsShowOnMap'),
  newCatches('prefsNewCatches'),
  messages('prefsMessages'),
  eventReminders('prefsEventReminders'),
  eventStatusUpdates('prefsRunStatusUpdates'),
  organizerUpdates('prefsOrganizerUpdates'),
  weeklyDigest('prefsWeeklyDigest'),
  // Profile answers other guests see (#2493, FIX-8). The switch shows the
  // answer when on; the stored field is its hide switch, so it is inverted.
  showReligion('prefsHideReligion'),
  showRelationshipGoal('prefsHideRelationshipGoal'),
  showDrinking('prefsHideDrinking'),
  showSmoking('prefsHideSmoking'),
  showChildren('prefsHideChildren');

  const SettingsPreference(this.fieldName);

  final String fieldName;

  /// Builds a typed profile patch toggling this preference. Each preference
  /// maps to exactly one boolean field on `users/{uid}` — the switch keeps the
  /// preference → field mapping explicit and compile-checked.
  UpdateUserProfilePatch patch(bool value) {
    return switch (this) {
      SettingsPreference.showInCrossPaths => UpdateUserProfilePatch(
        prefsShowInCrossPaths: value,
      ),
      SettingsPreference.crossPathsInvitations => UpdateUserProfilePatch(
        prefsCrossPathsInvitations: value,
      ),
      SettingsPreference.showOnMap => UpdateUserProfilePatch(
        prefsShowOnMap: value,
      ),
      SettingsPreference.newCatches => UpdateUserProfilePatch(
        prefsNewCatches: value,
      ),
      SettingsPreference.messages => UpdateUserProfilePatch(
        prefsMessages: value,
      ),
      SettingsPreference.eventReminders => UpdateUserProfilePatch(
        prefsEventReminders: value,
      ),
      SettingsPreference.eventStatusUpdates => UpdateUserProfilePatch(
        prefsRunStatusUpdates: value,
      ),
      SettingsPreference.organizerUpdates => UpdateUserProfilePatch(
        prefsOrganizerUpdates: value,
      ),
      SettingsPreference.weeklyDigest => UpdateUserProfilePatch(
        prefsWeeklyDigest: value,
      ),
      SettingsPreference.showReligion => UpdateUserProfilePatch(
        prefsHideReligion: !value,
      ),
      SettingsPreference.showRelationshipGoal => UpdateUserProfilePatch(
        prefsHideRelationshipGoal: !value,
      ),
      SettingsPreference.showDrinking => UpdateUserProfilePatch(
        prefsHideDrinking: !value,
      ),
      SettingsPreference.showSmoking => UpdateUserProfilePatch(
        prefsHideSmoking: !value,
      ),
      SettingsPreference.showChildren => UpdateUserProfilePatch(
        prefsHideChildren: !value,
      ),
    };
  }
}

/// **Pattern A: Action controller + static Mutations**
///
/// Owns settings writes so the settings screen stays focused on local toggles,
/// confirmation UI, and rendering.
@riverpod
class SettingsController extends _$SettingsController {
  static final savePreferenceMutation = Mutation<void>();
  static final requestAccountDeletionMutation = Mutation<void>();
  static final previewAccountDeletionMutation =
      Mutation<AccountDeletionPreview?>();
  static final unblockUserMutation = Mutation<void>();
  static final saveHostAnalyticsMutation = Mutation<void>();

  Future<void>? _operationInFlight;

  @override
  void build() {}

  Future<void> saveHostAnalytics(bool granted) => _trackOperation(
    () => withAppErrorContext(
      () => ref.read(appAnalyticsProvider).setHostAnalyticsPermission(granted),
      context: const AppErrorContext(
        operation: AppOperation.localPersistence,
        action: 'save Host analytics choice',
        resource: 'host_analytics_choice',
      ),
    ),
  );

  Future<void> savePreference({
    required SettingsPreference preference,
    required bool value,
  }) {
    return _trackOperation(
      () => _savePreference(preference: preference, value: value),
    );
  }

  Future<void> _savePreference({
    required SettingsPreference preference,
    required bool value,
  }) async {
    final uid = requireSignedInUid(ref, action: 'save settings');
    await ref
        .read(userProfileRepositoryProvider)
        .updateUserProfile(uid: uid, patch: preference.patch(value));
  }

  /// Asked before the person confirms, so nothing surprises them afterwards.
  Future<AccountDeletionPreview?> previewAccountDeletion() =>
      ref.read(safetyRepositoryProvider).previewAccountDeletion();

  Future<void> requestAccountDeletion() {
    return _trackOperation(_requestAccountDeletion);
  }

  Future<void> _requestAccountDeletion() async {
    await ref.read(safetyRepositoryProvider).requestAccountDeletion();
    ref.read(authSessionControllerProvider.notifier).clearLocalFlowState();
  }

  Future<void> unblockUser({required String targetUserId}) {
    return _trackOperation(
      () => ref
          .read(safetyRepositoryProvider)
          .unblockUser(targetUserId: targetUserId),
    );
  }

  Future<void> _trackOperation(Future<void> Function() operation) {
    final active = _operationInFlight;
    if (active != null) return active;

    final future = Future<void>.sync(operation);
    _operationInFlight = future;
    future.then<void>(
      (_) => _clearOperation(future),
      onError: (Object _, StackTrace _) => _clearOperation(future),
    );
    return future;
  }

  void _clearOperation(Future<void> operation) {
    if (identical(_operationInFlight, operation)) {
      _operationInFlight = null;
    }
  }
}
