import 'dart:async';

import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/profile_edit_screen.dart';
import 'package:catch_host_app/organizer/profile_preview_screen.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_switcher_sheet.dart';
import 'package:catch_host_app/organizer/settings_body.dart';
import 'package:catch_host_app/organizer/settings_state.dart';
import 'package:catch_host_app/organizer/settings_usage_sharing_dialog.dart';
import 'package:catch_host_app/organizer/team/host_team_management_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/account/account_deletion_dialog.dart';
import 'package:catch_pages/account/auth_session_controller.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The host's own settings: their profile, guest-message notifications, the
/// organizers they run, their account and signing out. Every switch and row runs an existing command:
/// the profile preference, the host profile save, the organizer selection,
/// account deletion and sign-out.
class OrganizerSettingsScreen extends ConsumerStatefulWidget {
  const OrganizerSettingsScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  ConsumerState<OrganizerSettingsScreen> createState() =>
      _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<OrganizerSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.initialOrganizerId),
    );
    final scope = read.scope;
    final commands = [
      (
        OrganizerSettingsAction.signOut,
        AuthSessionController.signOutMutation,
        AppErrorContext.auth,
      ),
      (
        OrganizerSettingsAction.closeOrganizer,
        HostTeamManagementController.closeOrganizerMutation,
        AppErrorContext.organizer,
      ),
      (
        OrganizerSettingsAction.deleteAccount,
        SettingsController.previewAccountDeletionMutation,
        AppErrorContext.auth,
      ),
      (
        OrganizerSettingsAction.deleteAccount,
        SettingsController.requestAccountDeletionMutation,
        AppErrorContext.auth,
      ),
      (
        OrganizerSettingsAction.shareUsage,
        SettingsController.saveHostAnalyticsMutation,
        AppErrorContext.profile,
      ),
      (
        OrganizerSettingsAction.messages,
        SettingsController.savePreferenceMutation,
        AppErrorContext.profile,
      ),
    ];
    keepNewestMutationFailure(ref, [
      for (final (_, mutation, _) in commands) mutation,
    ]);
    OrganizerSettingsAction? running;
    final failed = <OrganizerSettingsAction, String>{};
    for (final (action, mutation, errorContext) in commands) {
      final command = ref.watch(mutation);
      // The switches save one after the other, so they never hold the page.
      if (command.isPending &&
          action != OrganizerSettingsAction.messages &&
          action != OrganizerSettingsAction.shareUsage) {
        running = action;
      }
      if (failedMutationError(command) case final error?) {
        final reason = appErrorMessage(
          error,
          l10n: l10n,
          context: errorContext,
        );
        failed[action] = action == OrganizerSettingsAction.deleteAccount
            ? '${l10n.settingsNotDeleted} $reason'
            : reason;
      }
    }
    final Widget body;
    if (scope == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      final profileRead = catchAsyncStateFromAsyncValue(
        ref.watch(watchUserProfileProvider),
      );
      final profile = profileRead.value;
      final hostProfileRead = catchAsyncStateFromAsyncValue(
        ref.watch(watchHostProfileProvider(scope.uid)),
      );
      final hostProfile = hostProfileRead.value;
      // The name the team sees: the host profile's, never the guest
      // profile's.
      final hostName = hostProfile?.displayName.trim();
      final name = hostName != null && hostName.isNotEmpty ? hostName : null;
      final state = OrganizerSettingsState(
        name: name,
        phone: settingsMaskedPhone(profile?.phoneNumber),
        organizerNames: [for (final item in scope.organizers) item.name],
        ownedOrganizerName: switch (scope.organizer) {
          final organizer?
              when organizer.isOwnedBy(scope.uid) && !organizer.archived =>
            organizer.name,
          _ => null,
        },
        messagesOn: profile?.prefsMessages,
        sharesUsage: ref.read(appAnalyticsProvider).hostAnalyticsChoiceGranted,
        running: running,
        failed: failed,
        hasProfile: hostProfile != null,
        profileRead: hostProfileRead.hasData,
        accountError: profileRead.hasData
            ? hostProfileRead.hasData
                  ? null
                  : hostProfileRead.error
            : profileRead.error,
      );
      body = OrganizerSettingsBody(
        state: state,
        onMessages: (value) => unawaited(_saveMessages(value)),
        onUsageSharing: (value) => unawaited(_saveUsageSharing(value)),
        onRetry: () => ref
          ..invalidate(watchUserProfileProvider)
          ..invalidate(watchHostProfileProvider(scope.uid)),
        onAction: (action) =>
            unawaited(_act(scope, hostProfile, state, action)),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-settings-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerSettingsTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }

  Future<void> _saveMessages(bool value) async {
    try {
      await SettingsController.savePreferenceMutation.run(
        ref,
        (tx) => tx
            .get(settingsControllerProvider.notifier)
            .savePreference(
              preference: SettingsPreference.messages,
              value: value,
            ),
      );
    } on Object {
      // The page says why over the switch, which the profile listener keeps
      // where it was.
    }
  }

  /// Turning sharing on first says what is shared; turning it off is
  /// immediate.
  Future<void> _saveUsageSharing(bool value) async {
    if (value) {
      final agreed = await showHostAnalyticsConsentDialog(context);
      if (agreed != true || !mounted) return;
    }
    try {
      await SettingsController.saveHostAnalyticsMutation.run(
        ref,
        (tx) => tx
            .get(settingsControllerProvider.notifier)
            .saveHostAnalytics(value),
      );
    } on Object {
      // The page says why over the switch, which reads the choice the device
      // kept.
    }
  }

  Future<void> _act(
    HostOrganizerScope scope,
    HostProfile? hostProfile,
    OrganizerSettingsState state,
    OrganizerSettingsAction action,
  ) async {
    switch (action) {
      case OrganizerSettingsAction.editName:
        await openHostProfileEditor(context, hostProfile: hostProfile);
      case OrganizerSettingsAction.previewProfile:
        if (hostProfile == null) return;
        await openHostProfilePreview(
          context,
          profile: hostProfile,
          organizers: scope.organizers,
        );
      case OrganizerSettingsAction.switchOrganizer:
        final selected = scope.organizer;
        if (selected == null) return;
        final organizerId = await showHostOrganizerSwitcherSheet(
          context: context,
          uid: scope.uid,
          organizers: scope.organizers,
          selectedOrganizerId: selected.id,
        );
        if (!mounted || organizerId == null) return;
        ref
            .read(hostOrganizerSelectionProvider(scope.uid).notifier)
            .select(organizerId);
        hostSwitchTo(
          context,
          Routes.hostOrganizerScreen,
          query: {'organizerId': organizerId},
        );
      case OrganizerSettingsAction.closeOrganizer:
        if (scope.organizer case final organizer?) {
          await _closeOrganizer(organizer);
        }
      case OrganizerSettingsAction.help:
        await context.pushNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: const {'tab': 'help'},
        );
      case OrganizerSettingsAction.messages ||
          OrganizerSettingsAction.shareUsage:
        // A switch, with its own callback.
        return;
      case OrganizerSettingsAction.deleteAccount:
        await _deleteAccount(scope);
      case OrganizerSettingsAction.signOut:
        await _signOut();
    }
  }

  Future<void> _closeOrganizer(Organizer organizer) async {
    final l10n = context.l10n;
    final confirmed = await showConfirmDangerDialog(
      context: context,
      title: l10n.hostOrganizerCloseTitle(organizer: organizer.name),
      message: l10n.hostOrganizerCloseBody,
      confirmLabel: l10n.hostOrganizerCloseConfirm,
    );
    if (confirmed != true || !mounted) return;
    try {
      await HostTeamManagementController.closeOrganizerMutation.run(
        ref,
        (tx) => tx
            .get(hostTeamManagementControllerProvider.notifier)
            .closeOrganizer(organizer.id),
      );
    } on Object {
      // The page says why over the row, from the mutation.
      return;
    }
    if (!mounted) return;
    showCatchNotice(
      context,
      l10n.hostOrganizerCloseDone(organizer: organizer.name),
    );
  }

  Future<void> _deleteAccount(HostOrganizerScope scope) async {
    final l10n = context.l10n;
    AccountDeletionPreview? preview;
    try {
      preview = await SettingsController.previewAccountDeletionMutation.run(
        ref,
        (tx) => tx
            .get(settingsControllerProvider.notifier)
            .previewAccountDeletion(),
      );
    } on Object {
      // The page says why over the row, from the mutation.
      return;
    }
    if (!mounted) return;
    if (preview == null) {
      // This server cannot say it beforehand. An owner with a team still
      // hands over first.
      final owned = scope.organizers
          .where(
            (organizer) =>
                organizer.isOwnedBy(scope.uid) &&
                !organizer.archived &&
                organizer.hostUserIds.any((uid) => uid != scope.uid),
          )
          .firstOrNull;
      if (owned != null) {
        preview = AccountDeletionPreview(
          refusal: l10n.hostAccountDeletionOwnerBody(organizer: owned.name),
        );
      }
    }
    final confirmed = await confirmAccountDeletion(
      context: context,
      preview: preview,
      message: l10n.hostAccountDeletionConfirmation,
    );
    if (!confirmed || !mounted) return;
    try {
      await SettingsController.requestAccountDeletionMutation.run(
        ref,
        (tx) => tx
            .get(settingsControllerProvider.notifier)
            .requestAccountDeletion(),
      );
    } on Object {
      // The page says why, from the mutation.
      return;
    }
    if (mounted) hostSwitchTo(context, Routes.startScreen);
  }

  Future<void> _signOut() async {
    try {
      await AuthSessionController.signOutMutation.run(
        ref,
        (tx) async => tx.get(authSessionControllerProvider.notifier).signOut(),
      );
    } on Object {
      // The page says why, from the mutation.
      return;
    }
    if (mounted) hostSwitchTo(context, Routes.startScreen);
  }
}
