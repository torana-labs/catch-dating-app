import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/force_update_provider.dart';
import 'package:catch_dating_app/contexts/profiles/data/public_profiles_lookup.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/contexts/safety/data/safety_repository.dart';
import 'package:catch_dating_app/host_memberships/host_memberships.dart';
import 'package:catch_dating_app/pages/account/auth_session_controller.dart';
import 'package:catch_dating_app/pages/account/settings_controller.dart';
import 'package:catch_dating_app/safety/presentation/host_analytics_consent_dialog.dart';
import 'package:catch_dating_app/safety/presentation/settings_account_state.dart';
import 'package:catch_dating_app/safety/presentation/settings_account_view_model.dart';
import 'package:catch_dating_app/safety/presentation/settings_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'blocked_account_tile.dart';
part 'settings_preference_section.dart';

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
      ref.read(SettingsController.saveHostAnalyticsMutation).isPending ||
      ref.read(SettingsController.requestAccountDeletionMutation).isPending ||
      ref.read(AuthSessionController.signOutMutation).isPending ||
      ref.read(SettingsController.unblockUserMutation).isPending;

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

    final confirmed = await showConfirmDangerDialog(
      context: context,
      title: context.l10n.safetySettingsScreenTitleDeleteAccount,
      message: context.l10n.safetySettingsScreenMessageThisRemovesYourPublic,
      confirmLabel: context.l10n.sharedActionDelete,
    );
    if (confirmed != true || !mounted || _operationPending) return;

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

  Future<void> _chooseHostAnalytics() async {
    if (_operationPending) return;
    final granted = await showHostAnalyticsConsentDialog(context);
    if (granted == null || !mounted || _operationPending) return;
    try {
      await SettingsController.saveHostAnalyticsMutation.run(
        ref,
        (tx) => tx
            .get(settingsControllerProvider.notifier)
            .saveHostAnalytics(granted),
      );
    } catch (_) {
      // The mutation listener owns the localized failure message.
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

  void _openHostApp() {
    unawaited(
      _launchExternalLink(
        _SettingsExternalLinkAction.hostApp,
        () async => ref
            .read(externalLinkControllerProvider)
            .openHostApp(brand: await ref.read(liveBrandProvider.future)),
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

  void _unblockUser(String targetUserId) {
    if (_operationPending) return;
    unawaited(
      SettingsController.unblockUserMutation.run(
        ref,
        (tx) async => tx
            .get(settingsControllerProvider.notifier)
            .unblockUser(targetUserId: targetUserId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final packageInfoAsync = ref.watch(appPackageInfoProvider);
    final packageInfo = catchAsyncStateFromAsyncValue(packageInfoAsync).value;
    final version = packageInfo?.version ?? '—';
    final userProfileAsync = ref.watch(watchUserProfileProvider);
    final userProfile = catchAsyncStateFromAsyncValue(userProfileAsync).value;
    final blockedUsersAsync = ref.watch(watchBlockedUsersProvider);
    final blockedUsers = catchAsyncStateFromAsyncValue(blockedUsersAsync).value;
    final blockedProfilesAsync = blockedUsers == null || blockedUsers.isEmpty
        ? const AsyncData(<String, PublicProfile>{})
        : ref.watch(
            publicProfilesByIdsProvider(
              PublicProfilesQuery(blockedUsers.map((blocked) => blocked.uid)),
            ),
          );

    if (userProfile != null && userProfile.uid != _seededUid) {
      _seededUid = userProfile.uid;
      _preferences = SettingsPreferenceValues.fromProfile(userProfile);
    }

    final state = buildSettingsAccountState(
      profile: userProfileAsync,
      preferences: _preferences,
      blockedUsers: blockedUsersAsync,
      blockedProfiles: blockedProfilesAsync,
      mutations: SettingsMutationState(
        savingPreference: ref
            .watch(SettingsController.savePreferenceMutation)
            .isPending,
        deletingAccount: ref
            .watch(SettingsController.requestAccountDeletionMutation)
            .isPending,
        signingOut: ref.watch(AuthSessionController.signOutMutation).isPending,
        unblocking: ref.watch(SettingsController.unblockUserMutation).isPending,
      ),
    );
    final operationPending =
        state.mutations.operationPending ||
        _pendingExternalLink != null ||
        ref.watch(SettingsController.saveHostAnalyticsMutation).isPending;
    final preferenceChangesBlocked =
        operationPending ||
        state.profile.status != SettingsProfileStatus.loaded;
    final isHost = AppConfig.appRole.isHost;

    ref.listen(SettingsController.unblockUserMutation, (previous, current) {
      if (previous?.isPending == true && current.isSuccess) {
        showCatchNotice(context, l10n.safetyAccountUnblockedMessage);
      }
    });

    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        AuthSessionController.signOutMutation,
        SettingsController.savePreferenceMutation,
        SettingsController.requestAccountDeletionMutation,
        SettingsController.unblockUserMutation,
        SettingsController.saveHostAnalyticsMutation,
      ],
    );
    VoidCallback? open(String routeName) =>
        operationPending ? null : () => context.pushNamed(routeName);
    VoidCallback? openExternal(_SettingsExternalLinkAction action, Uri? uri) =>
        uri == null || operationPending
        ? null
        : () => _openExternal(action, uri);
    bool linkPending(_SettingsExternalLinkAction action) =>
        _pendingExternalLink == action;

    return PopScope(
      canPop: !operationPending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('settings-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.safetySettingsScreenTitleSettings,
            kicker: userProfile?.name,
            back: CatchTopBarBack(label: l10n.youBack),
          ),
          body: CatchPageBody.screen(
            lane: CatchPageBodySize.reading,
            variant: CatchPageBodyVariant.fixed,
            children: [
              SettingsNotificationsSection(
                state: state,
                preferenceChangesBlocked: preferenceChangesBlocked,
                onSave: _savePref,
                onOpenWhatsApp: open(Routes.messagingPermissionsScreen.name),
              ),
              SettingsPrivacySection(
                state: state,
                preferenceChangesBlocked: preferenceChangesBlocked,
                enabled: !operationPending,
                onSave: _savePref,
                hostAnalyticsValue: isHost
                    ? (ref.read(appAnalyticsProvider).hostAnalyticsChoiceGranted
                          ? l10n.hostAnalyticsPrivacyOn
                          : l10n.hostAnalyticsPrivacyOff)
                    : null,
                onHostAnalytics: operationPending ? null : _chooseHostAnalytics,
                onOpenFilters: isHost ? null : open(Routes.filtersScreen.name),
                onRetryBlocked: operationPending
                    ? null
                    : () => ref.invalidate(watchBlockedUsersProvider),
                onUnblock: _unblockUser,
              ),
              if (!isHost)
                CatchStack(
                  children: [
                    SettingsProfileAnswersSection(
                      state: state,
                      preferenceChangesBlocked: preferenceChangesBlocked,
                      onSave: _savePref,
                    ),
                    CatchText(
                      l10n.safetySettingsScreenBodyProfileAnswers,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  ],
                ),
              SettingsAccountSection(
                profile: state.profile,
                onRetryProfile: operationPending
                    ? null
                    : () => ref.invalidate(watchUserProfileProvider),
                onReviewForms: open(Routes.formProfilesScreen.name),
                onPayments: open(Routes.paymentHistoryScreen.name),
                onReviews: open(Routes.reviewsHistoryScreen.name),
                onLaunchAccess: open(Routes.launchAccessScreen.name),
                onHostApp: operationPending ? null : _openHostApp,
                hostAppPending: linkPending(
                  _SettingsExternalLinkAction.hostApp,
                ),
              ),
              SettingsHelpSection(
                onHelp: openExternal(
                  _SettingsExternalLinkAction.helpSupport,
                  AppConfig.helpUrl,
                ),
                helpPending: linkPending(
                  _SettingsExternalLinkAction.helpSupport,
                ),
                onTerms: openExternal(
                  _SettingsExternalLinkAction.terms,
                  AppConfig.termsUrl,
                ),
                termsPending: linkPending(_SettingsExternalLinkAction.terms),
                onPrivacyPolicy: openExternal(
                  _SettingsExternalLinkAction.privacyPolicy,
                  AppConfig.privacyPolicyUrl,
                ),
                privacyPolicyPending: linkPending(
                  _SettingsExternalLinkAction.privacyPolicy,
                ),
                showHelp: AppConfig.helpUrl != null,
                showTerms: AppConfig.termsUrl != null,
                showPrivacyPolicy: AppConfig.privacyPolicyUrl != null,
                onSignOut: operationPending ? null : _signOut,
                signingOut: state.mutations.signingOut,
                onDeleteAccount: operationPending
                    ? null
                    : _confirmDeleteAccount,
                deletingAccount: state.mutations.deletingAccount,
              ),
              CatchText(
                l10n.safetySettingsScreenTextVersionMade(version: version),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.tertiary,
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _SettingsExternalLinkAction { hostApp, privacyPolicy, helpSupport, terms }

/// The account: phone and email, then where the guest's own records live,
/// with the form review in place of the details while the profile is missing.
class SettingsAccountSection extends StatelessWidget {
  const SettingsAccountSection({
    super.key,
    required this.profile,
    required this.onRetryProfile,
    required this.onReviewForms,
    required this.onPayments,
    required this.onReviews,
    required this.onLaunchAccess,
    required this.onHostApp,
    this.hostAppPending = false,
  });

  final SettingsProfileState profile;
  final VoidCallback? onRetryProfile;
  final VoidCallback? onReviewForms;
  final VoidCallback? onPayments;
  final VoidCallback? onReviews;
  final VoidCallback? onLaunchAccess;
  final VoidCallback? onHostApp;
  final bool hostAppPending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spinner = CatchLoadingIndicator.inline(
      color: CatchTokens.of(context).ink2,
    );
    return CatchSection(
      title: l10n.safetySettingsScreenTitleAccount,
      children: [
        if (profile.isError)
          CatchLocalizedErrorState(
            profile.error!,
            mode: CatchErrorStateMode.compact,
            onRetry: onRetryProfile,
          )
        else if (profile.isMissing)
          CatchIndexRow(
            title: l10n.safetySettingsScreenTitleAccountUnavailable,
            body: l10n.safetySettingsScreenMessageSignOutAndSign,
            density: CatchIndexRowSize.regular,
            chevron: true,
            onTap: onReviewForms,
          ),
        CatchIndexRow(
          title: l10n.safetySettingsScreenTitlePhoneNumber,
          value: profile.phoneNumber,
          density: CatchIndexRowSize.regular,
          onTap: null,
        ),
        CatchIndexRow(
          title: l10n.safetySettingsScreenTitleEmail,
          value: profile.email,
          density: CatchIndexRowSize.regular,
          onTap: null,
        ),
        CatchIndexRow(
          key: SettingsKeys.paymentHistoryRow,
          title: l10n.safetySettingsScreenTitlePaymentHistory,
          subtitle: l10n.safetySettingsScreenBodyBookingsAndReceipts,
          density: CatchIndexRowSize.regular,
          chevron: true,
          onTap: onPayments,
        ),
        CatchIndexRow(
          key: SettingsKeys.reviewHistoryRow,
          title: l10n.safetySettingsScreenTitleReviewHistory,
          subtitle: l10n.safetySettingsScreenBodyEventsYouReviewed,
          density: CatchIndexRowSize.regular,
          chevron: true,
          onTap: onReviews,
        ),
        const HostMembershipProfileSection(),
        CatchIndexRow(
          key: SettingsKeys.launchAccessRow,
          title:
              l10n.launchAccessLaunchAccessApplicationScreenTextJoinTheNextCity,
          meta:
              l10n.launchAccessLaunchAccessApplicationScreenTextTellUsWhereYou,
          density: CatchIndexRowSize.regular,
          chevron: true,
          onTap: onLaunchAccess,
        ),
        CatchIndexRow(
          key: SettingsKeys.hostAppRow,
          title: l10n.safetySettingsScreenTitleCatchHost,
          subtitle: l10n.safetySettingsScreenBodyManageEventsAndOrganizers,
          density: CatchIndexRowSize.regular,
          trailing: hostAppPending ? spinner : null,
          chevron: !hostAppPending,
          onTap: onHostApp,
        ),
      ],
    );
  }
}

/// Help, the legal pages, signing out and deleting the account.
class SettingsHelpSection extends StatelessWidget {
  const SettingsHelpSection({
    super.key,
    required this.onHelp,
    required this.onTerms,
    required this.onPrivacyPolicy,
    required this.onSignOut,
    required this.onDeleteAccount,
    this.showHelp = true,
    this.showTerms = true,
    this.showPrivacyPolicy = true,
    this.helpPending = false,
    this.termsPending = false,
    this.privacyPolicyPending = false,
    this.signingOut = false,
    this.deletingAccount = false,
  });

  final VoidCallback? onHelp;
  final VoidCallback? onTerms;
  final VoidCallback? onPrivacyPolicy;
  final VoidCallback? onSignOut;
  final VoidCallback? onDeleteAccount;
  final bool showHelp;
  final bool showTerms;
  final bool showPrivacyPolicy;
  final bool helpPending;
  final bool termsPending;
  final bool privacyPolicyPending;
  final bool signingOut;
  final bool deletingAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spinner = CatchLoadingIndicator.inline(
      color: CatchTokens.of(context).ink2,
    );
    return CatchSection(
      title: l10n.settingsHelpTitle,
      children: [
        if (showHelp)
          CatchIndexRow(
            key: SettingsKeys.helpSupportRow,
            title: l10n.safetySettingsScreenTitleHelpSupport,
            density: CatchIndexRowSize.regular,
            trailing: helpPending ? spinner : null,
            chevron: !helpPending,
            onTap: onHelp,
          ),
        if (showTerms)
          CatchIndexRow(
            key: SettingsKeys.termsRow,
            title: l10n.safetySettingsScreenTitleTerms,
            density: CatchIndexRowSize.regular,
            trailing: termsPending ? spinner : null,
            chevron: !termsPending,
            onTap: onTerms,
          ),
        if (showPrivacyPolicy)
          CatchIndexRow(
            key: SettingsKeys.privacyPolicyRow,
            title: l10n.safetySettingsScreenTitlePrivacyPolicy,
            density: CatchIndexRowSize.regular,
            trailing: privacyPolicyPending ? spinner : null,
            chevron: !privacyPolicyPending,
            onTap: onPrivacyPolicy,
          ),
        CatchIndexRow(
          key: SettingsKeys.signOutRow,
          icon: CatchIcons.signOut,
          iconTone: CatchIndexRowTone.danger,
          title: l10n.safetySettingsScreenTitleLogOut,
          density: CatchIndexRowSize.regular,
          trailing: signingOut ? spinner : null,
          onTap: onSignOut,
        ),
        CatchIndexRow(
          key: SettingsKeys.deleteAccountRow,
          icon: CatchIcons.delete,
          iconTone: CatchIndexRowTone.danger,
          title: l10n.safetySettingsScreenTitleDeleteAccount658588,
          density: CatchIndexRowSize.regular,
          trailing: deletingAccount ? spinner : null,
          onTap: onDeleteAccount,
        ),
      ],
    );
  }
}
