import 'dart:async';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_consumer_app/settings/settings_account_state.dart';
import 'package:catch_consumer_app/settings/settings_account_view_model.dart';
import 'package:catch_consumer_app/settings/settings_keys.dart';
import 'package:catch_consumer_app/settings/settings_rows.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/account/auth_session_controller.dart';
import 'package:catch_pages/account/account_deletion_dialog.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  SettingsPreferenceValues _preferences =
      const SettingsPreferenceValues.defaults();
  String? _seededUid;
  _SettingsExternalLinkAction? _pendingExternalLink;

  bool get _operationPending =>
      _pendingExternalLink != null ||
      ref.read(SettingsController.savePreferenceMutation).isPending ||
      ref.read(SettingsController.previewAccountDeletionMutation).isPending ||
      ref.read(SettingsController.requestAccountDeletionMutation).isPending ||
      ref.read(AuthSessionController.signOutMutation).isPending;

  Future<void> _savePref({
    required SettingsPreference preference,
    required bool value,
  }) async {
    if (_operationPending) return;

    final previousPreferences = _preferences;
    setState(() {
      _preferences = _preferences.copyWithPreference(preference, value);
    });

    // Track error locally to avoid reading mutation state that could have
    // been overwritten by a concurrent call (matching _savePref is guarded
    // by the toggle disabled state, but capturing the result is safer).
    bool hadError = false;
    try {
      await SettingsController.savePreferenceMutation.run(
        ref,
        (tx) async => tx
            .get(settingsControllerProvider.notifier)
            .savePreference(preference: preference, value: value),
      );
    } catch (_) {
      hadError = true;
      // listenToCatchMutationErrors owns user-facing error display.
    }

    if (!mounted) return;
    if (hadError) {
      setState(() => _preferences = previousPreferences);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    if (_operationPending) return;

    final AccountDeletionPreview? preview;
    try {
      preview = await SettingsController.previewAccountDeletionMutation.run(
        ref,
        (tx) async => tx
            .get(settingsControllerProvider.notifier)
            .previewAccountDeletion(),
      );
    } catch (_) {
      // listenToCatchMutationErrors owns user-facing error display.
      return;
    }
    if (!mounted) return;
    final confirmed = await confirmAccountDeletion(
      context: context,
      preview: preview,
      message: context.l10n.safetySettingsScreenMessageThisRemovesYourPublic,
    );
    if (!confirmed || !mounted || _operationPending) return;

    try {
      await SettingsController.requestAccountDeletionMutation.run(
        ref,
        (tx) async => tx
            .get(settingsControllerProvider.notifier)
            .requestAccountDeletion(),
      );
    } catch (_) {
      // listenToCatchMutationErrors owns user-facing error display.
    }
  }

  Future<void> _signOut() async {
    if (_operationPending) return;

    try {
      await AuthSessionController.signOutMutation.run(
        ref,
        (tx) async => tx.get(authSessionControllerProvider.notifier).signOut(),
      );
    } catch (_) {
      // listenToCatchMutationErrors owns user-facing error display.
    }
  }

  void _openExternal(_SettingsExternalLinkAction action, Uri uri) {
    unawaited(
      _launchExternalLink(
        action,
        () => ref.read(externalLinkControllerProvider).openExternal(uri),
      ),
    );
  }

  Future<void> _launchExternalLink(
    _SettingsExternalLinkAction action,
    Future<bool> Function() launch,
  ) async {
    if (_operationPending) return;

    setState(() => _pendingExternalLink = action);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async-callback:_SettingsScreenState._launchExternalLink:await:launch watch CAT156 -- Existing bounded review signal at _SettingsScreenState._launchExternalLink (await:launch). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      opened = await launch();
    } catch (_) {
      // ExternalLinkController retains the backend context; this route owns
      // the visible result for both thrown and false launcher outcomes.
    } finally {
      if (mounted) {
        setState(() => _pendingExternalLink = null);
      }
    }

    if (!mounted || opened) return;
    showCatchNotice(
      context,
      context.l10n.safetySettingsScreenExternalLinkOpenFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final packageInfoAsync = ref.watch(appPackageInfoProvider);
    final packageInfo = catchAsyncStateFromAsyncValue(packageInfoAsync).value;
    final version = packageInfo?.version;
    final userProfileAsync = ref.watch(watchUserProfileProvider);
    final userProfile = catchAsyncStateFromAsyncValue(userProfileAsync).value;
    final blockedUsersAsync = ref.watch(watchBlockedUsersProvider);

    if (userProfile != null && userProfile.uid != _seededUid) {
      _seededUid = userProfile.uid;
      _preferences = SettingsPreferenceValues.fromProfile(userProfile);
    }

    final state = buildSettingsAccountState(
      profile: userProfileAsync,
      preferences: _preferences,
      blockedUsers: blockedUsersAsync,
      mutations: SettingsMutationState(
        savingPreference: ref
            .watch(SettingsController.savePreferenceMutation)
            .isPending,
        deletingAccount:
            ref
                .watch(SettingsController.previewAccountDeletionMutation)
                .isPending ||
            ref
                .watch(SettingsController.requestAccountDeletionMutation)
                .isPending,
        signingOut: ref.watch(AuthSessionController.signOutMutation).isPending,
      ),
    );
    final operationPending =
        state.mutations.operationPending || _pendingExternalLink != null;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        AuthSessionController.signOutMutation,
        SettingsController.savePreferenceMutation,
        SettingsController.previewAccountDeletionMutation,
        SettingsController.requestAccountDeletionMutation,
      ],
    );
    VoidCallback? open(String routeName) =>
        operationPending ? null : () => context.pushNamed(routeName);
    void retryAccount() => ref.invalidate(watchUserProfileProvider);

    return PopScope(
      canPop: !operationPending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('settings-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.safetySettingsScreenTitleSettings,
            back: CatchTopBarBack(label: l10n.youBack),
          ),
          body: CatchSettingsBody(
            // What stops the rest from working comes before it.
            header: switch (state.profile.status) {
              SettingsProfileStatus.error => CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                title: l10n.settingsAccountFailed,
                body: appErrorMessage(state.profile.error!, l10n: l10n),
                actions: [
                  CatchNoticeAction(
                    label: l10n.coreCatchErrorBannerLabelTryAgain,
                    onPressed: retryAccount,
                  ),
                ],
              ),
              SettingsProfileStatus.missing => CatchSection(
                children: [
                  CatchLinkRow(
                    key: SettingsKeys.setupRow,
                    title: l10n.safetySettingsScreenTitleAccountUnavailable,
                    support: l10n.safetySettingsScreenMessageSignOutAndSign,
                    onTap: open(Routes.formProfilesScreen.name),
                  ),
                ],
              ),
              _ => null,
            },
            groups: [
              CatchSettingsGroup(
                title: l10n.settingsNotificationsTitle,
                rows: settingsNotificationRows(
                  l10n,
                  state,
                  onSave: _savePref,
                  saving: operationPending,
                  onOpenWhatsApp: open(Routes.messagingPermissionsScreen.name),
                ),
              ),
              CatchSettingsGroup(
                title: l10n.safetySettingsScreenTitlePrivacySafety,
                rows: settingsPrivacyRows(
                  l10n,
                  state,
                  onSave: _savePref,
                  saving: operationPending,
                  onOpenFilters: open(Routes.filtersScreen.name),
                  onOpenBlocked: open(Routes.blockedPeopleScreen.name),
                ),
              ),
              CatchSettingsGroup(
                title: l10n.settingsHelpTitle,
                rows: [
                  for (final (key, title, action, uri) in [
                    (
                      SettingsKeys.helpSupportRow,
                      l10n.safetySettingsScreenTitleHelpSupport,
                      _SettingsExternalLinkAction.helpSupport,
                      AppConfig.helpUrl,
                    ),
                    (
                      SettingsKeys.termsRow,
                      l10n.safetySettingsScreenTitleTerms,
                      _SettingsExternalLinkAction.terms,
                      AppConfig.termsUrl,
                    ),
                    (
                      SettingsKeys.privacyPolicyRow,
                      l10n.safetySettingsScreenTitlePrivacyPolicy,
                      _SettingsExternalLinkAction.privacyPolicy,
                      AppConfig.privacyPolicyUrl,
                    ),
                  ])
                    if (uri != null)
                      CatchLinkRow(
                        key: key,
                        title: title,
                        busy: _pendingExternalLink == action,
                        onTap: operationPending
                            ? null
                            : () => _openExternal(action, uri),
                      ),
                ],
              ),
              CatchSettingsGroup(
                title: l10n.safetySettingsScreenTitleAccount,
                rows: settingsAccountRows(
                  l10n,
                  state,
                  onLaunchAccess: open(Routes.launchAccessScreen.name),
                  onDeleteAccount: operationPending
                      ? null
                      : _confirmDeleteAccount,
                ),
              ),
            ],
            leave: CatchSettingsLeave(
              buttonKey: SettingsKeys.signOutButton,
              label: l10n.safetySettingsScreenTitleLogOut,
              busy: state.mutations.signingOut,
              onPressed: operationPending ? null : _signOut,
            ),
            footnote: version == null
                ? null
                : l10n.safetySettingsScreenTextVersionMade(version: version),
          ),
        ),
      ),
    );
  }
}

enum _SettingsExternalLinkAction { privacyPolicy, helpSupport, terms }
