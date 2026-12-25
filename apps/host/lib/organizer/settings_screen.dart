import 'dart:async';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_host_app/organizer/host_profile_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/profile_preview_sheet.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_switcher_sheet.dart';
import 'package:catch_host_app/organizer/settings_body.dart';
import 'package:catch_host_app/organizer/settings_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_pages/account/auth_session_controller.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The host's own settings: guest-message notifications, the account, help,
/// signing out and the build. Every switch and row runs an existing command:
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
  bool _opening = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.initialOrganizerId),
    );
    final scope = read.scope;
    final busy =
        _opening ||
        ref.watch(AuthSessionController.signOutMutation).isPending ||
        ref.watch(SettingsController.requestAccountDeletionMutation).isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        AuthSessionController.signOutMutation,
        SettingsController.requestAccountDeletionMutation,
      ],
      errorContext: AppErrorContext.auth,
    );
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        SettingsController.savePreferenceMutation,
        HostProfileController.ensureProfileMutation,
        HostProfileController.saveProfileMutation,
      ],
      errorContext: AppErrorContext.profile,
    );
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
        messagesOn: profile?.prefsMessages,
        version: catchAsyncStateFromAsyncValue(
          ref.watch(appPackageInfoProvider),
        ).value?.version,
        guidesAvailable: AppConfig.helpUrl != null,
        termsAvailable: AppConfig.termsUrl != null,
        privacyAvailable: AppConfig.privacyPolicyUrl != null,
        busy: busy,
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
          back: CatchTopBarBack(
            label: l10n.hostOrganizerBack,
            onPressed: _close,
          ),
        ),
        body: body,
      ),
    );
  }

  void _close() => context.goNamed(
    Routes.hostOrganizerScreen.name,
    queryParameters: {'organizerId': ?widget.initialOrganizerId},
  );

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
      // The mutation listener shows the error; the profile listener keeps
      // the switch where it was.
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
        await _editName(hostProfile);
      case OrganizerSettingsAction.previewProfile:
        if (hostProfile == null) return;
        await showCatchBottomSheet<void>(
          context: context,
          builder: (_) => HostProfilePreviewSheet(
            profile: hostProfile,
            organizers: scope.organizers,
          ),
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
        context.goNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: {'organizerId': organizerId},
        );
      case OrganizerSettingsAction.connectedAgents:
        context.goNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: {
            'organizerId': ?(widget.initialOrganizerId ?? scope.organizer?.id),
            'tab': 'agents',
          },
        );
      case OrganizerSettingsAction.guides:
        await _open(AppConfig.helpUrl);
      case OrganizerSettingsAction.terms:
        await _open(AppConfig.termsUrl);
      case OrganizerSettingsAction.privacy:
        await _open(AppConfig.privacyPolicyUrl);
      case OrganizerSettingsAction.deleteAccount:
        await _deleteAccount();
      case OrganizerSettingsAction.signOut:
        await _signOut();
    }
  }

  Future<void> _editName(HostProfile? hostProfile) async {
    final draft = await showHostProfileSheet(
      context: context,
      hostProfile: hostProfile,
    );
    if (draft == null || !mounted) return;
    try {
      await HostProfileController.saveProfileMutation.run(
        ref,
        (tx) => tx
            .get(hostProfileControllerProvider.notifier)
            .saveDraft(draft, hasProfile: hostProfile != null),
      );
    } on Object {
      // The mutation listener shows the error.
    }
  }

  Future<void> _open(Uri? uri) async {
    if (uri == null || _opening) return;
    setState(() => _opening = true);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_SettingsScreenState._open:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opening an external link through the platform link controller; the widget holds only a local opening flag to stop double taps. Mechanical launcher feedback.
      opened = await ref.read(externalLinkControllerProvider).openExternal(uri);
    } on Object {
      // The notice below is the visible result of a failed launch.
    } finally {
      if (mounted) setState(() => _opening = false);
    }
    if (!opened && mounted) {
      showCatchNotice(
        context,
        context.l10n.safetySettingsScreenExternalLinkOpenFailed,
      );
    }
  }

  Future<void> _deleteAccount() async {
    final l10n = context.l10n;
    final confirmed = await showConfirmDangerDialog(
      context: context,
      title: l10n.safetySettingsScreenTitleDeleteAccount,
      message: l10n.hostAccountDeletionConfirmation,
      confirmLabel: l10n.sharedActionDelete,
    );
    if (confirmed != true || !mounted) return;
    try {
      await SettingsController.requestAccountDeletionMutation.run(
        ref,
        (tx) => tx
            .get(settingsControllerProvider.notifier)
            .requestAccountDeletion(),
      );
    } on Object {
      // The mutation listener shows the error.
      return;
    }
    if (mounted) context.go(Routes.startScreen.path);
  }

  Future<void> _signOut() async {
    try {
      await AuthSessionController.signOutMutation.run(
        ref,
        (tx) async => tx.get(authSessionControllerProvider.notifier).signOut(),
      );
    } on Object {
      // The mutation listener shows the error.
      return;
    }
    if (mounted) context.go(Routes.startScreen.path);
  }
}

/// Opens the sheet for the name, role and bio the team and guests see, and
/// returns what the person saved, or null when they closed it. A person with
/// no host profile starts from an empty name: it is never filled from their
/// guest profile.
Future<HostProfileDraft?> showHostProfileSheet({
  required BuildContext context,
  required HostProfile? hostProfile,
}) => showCatchBottomSheet<HostProfileDraft>(
  context: context,
  builder: (_) => _HostProfileSheet(
    initial: HostProfileDraft(
      name: hostProfile?.displayName ?? '',
      role: hostProfile?.roleTitle ?? '',
      bio: hostProfile?.bio ?? '',
    ),
  ),
);

/// The name, role and bio guests see on the host's profile, with Save.
class _HostProfileSheet extends StatefulWidget {
  const _HostProfileSheet({required this.initial});

  final HostProfileDraft initial;

  @override
  State<_HostProfileSheet> createState() => _HostProfileSheetState();
}

class _HostProfileSheetState extends State<_HostProfileSheet> {
  late HostProfileDraft _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    return CatchSheet.standard(
      title: l10n.hostOrganizerProfileTitle,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('settings-profile-save'),
        label: l10n.hostOrganizerProfileSave,
        role: CatchButtonEmphasis.commit,
        onPressed: _draft.name.trim().isEmpty
            ? null
            : () => Navigator.of(context).pop(
                HostProfileDraft(
                  name: _draft.name.trim(),
                  role: _draft.role.trim(),
                  bio: _draft.bio.trim(),
                ),
              ),
      ),
      child: CatchSection(
        dividers: CatchSectionPlacement.none,
        children: [
          CatchField.input(
            copy: copy,
            title: l10n.hostOrganizerProfileName,
            contract: CatchContractConstraints.hostProfileDocumentDisplayName,
            initialValue: _draft.name,
            onChanged: (value) => setState(
              () => _draft = HostProfileDraft(
                name: value,
                role: _draft.role,
                bio: _draft.bio,
              ),
            ),
          ),
          CatchField.input(
            copy: copy,
            title: l10n.hostOrganizerProfileRole,
            contract: CatchContractConstraints.hostProfileDocumentRoleTitle,
            initialValue: _draft.role,
            onChanged: (value) => _draft = HostProfileDraft(
              name: _draft.name,
              role: value,
              bio: _draft.bio,
            ),
          ),
          CatchField.input(
            copy: copy,
            title: l10n.hostOrganizerProfileBio,
            contract: CatchContractConstraints.hostProfileDocumentBio,
            initialValue: _draft.bio,
            minLines: 3,
            maxLines: 6,
            onChanged: (value) => _draft = HostProfileDraft(
              name: _draft.name,
              role: _draft.role,
              bio: value,
            ),
          ),
        ],
      ),
    );
  }
}
