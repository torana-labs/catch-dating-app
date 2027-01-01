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

  /// The write asked for last, until it is done: what it was, and its result.
  ({Object action, Future<void> result})? _newest;

  @override
  void build() {}

  Future<void> saveHostAnalytics(bool granted) => _inTurn(
    () => withAppErrorContext(
      () => ref.read(appAnalyticsProvider).setHostAnalyticsPermission(granted),
      context: const AppErrorContext(
        operation: AppOperation.localPersistence,
        action: 'save Host analytics choice',
        resource: 'host_analytics_choice',
      ),
    ),
    action: (_Write.hostAnalytics, granted),
  );

  Future<void> savePreference({
    required SettingsPreference preference,
    required bool value,
  }) {
    return _inTurn(
      () => _savePreference(preference: preference, value: value),
      action: (preference, value),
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
    return _inTurn(_requestAccountDeletion, action: _Write.deletion);
  }

  Future<void> _requestAccountDeletion() async {
    await ref.read(safetyRepositoryProvider).requestAccountDeletion();
    ref.read(authSessionControllerProvider.notifier).clearLocalFlowState();
  }

  Future<void> unblockUser({required String targetUserId}) {
    return _inTurn(
      () => ref
          .read(safetyRepositoryProvider)
          .unblockUser(targetUserId: targetUserId),
      action: (_Write.unblock, targetUserId),
    );
  }

  /// Sends one write after another, so a write never reports the result of
  /// another: one that is asked for while another is on its way waits for it,
  /// whatever comes of it. The same one asked for twice is sent once.
  Future<void> _inTurn(
    Future<void> Function() write, {
    required Object action,
  }) {
    final before = _newest;
    if (before?.action == action) return before!.result;

    final result = before == null
        ? Future<void>.sync(write)
        : before.result.then<void>(
            (_) => write(),
            onError: (Object _, StackTrace _) => write(),
          );
    _newest = (action: action, result: result);
    void done() {
      if (identical(_newest?.result, result)) _newest = null;
    }

    result.then<void>(
      (_) => done(),
      onError: (Object _, StackTrace _) => done(),
    );
    return result;
  }
}

enum _Write { hostAnalytics, deletion, unblock }
