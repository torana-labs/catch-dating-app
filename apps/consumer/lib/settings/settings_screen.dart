import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_consumer_app/settings/settings_account_state.dart';
import 'package:catch_consumer_app/settings/settings_account_view_model.dart';
import 'package:catch_consumer_app/settings/settings_keys.dart';
import 'package:catch_consumer_app/settings/settings_rows.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/account/account_deletion_dialog.dart';
import 'package:catch_pages/account/auth_session_controller.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_pages/profile/finish_profile_first.dart';
import 'package:catch_pages/profile/guest_form_check_controller.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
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

  /// What the server has, where a switch goes back to when its change fails.
  SettingsPreferenceValues _saved = const SettingsPreferenceValues.defaults();

  /// The change asked for last at each switch: only that one says where the
  /// switch ends up, and what went wrong.
  final _asked = <SettingsPreference, Object>{};
  String? _seededUid;
  Key? _pendingExternalLink;

  /// The switch or link pressed last. What went wrong stands over it until the
  /// guest tries that or something else.
  Key? _pressed;
  bool _linkFailed = false;

  /// The switches whose change did not go through, and why. Changes wait for
  /// each other, so more than one may fail after the last press.
  final _unsaved = <Key, Object>{};

  /// How many changes are on their way.
  int _saving = 0;

  bool get _operationPending => _leaving || _saving > 0;

  /// Something other than a switch is on its way.
  bool get _leaving =>
      _pendingExternalLink != null ||
      ref.read(SettingsController.previewAccountDeletionMutation).isPending ||
      ref.read(SettingsController.requestAccountDeletionMutation).isPending ||
      ref.read(AuthSessionController.signOutMutation).isPending;

  /// Starts what [row] does, with the last failure gone.
  void _begin(Key row) {
    for (final mutation in <Mutation<dynamic>>[
      SettingsController.previewAccountDeletionMutation,
      SettingsController.requestAccountDeletionMutation,
      AuthSessionController.signOutMutation,
    ]) {
      if (ref.read(mutation).hasError) mutation.reset(ref);
    }
    setState(() {
      _pressed = row;
      _linkFailed = false;
      _unsaved.clear();
    });
  }

  Future<void> _savePref({
    required Key row,
    required SettingsPreference preference,
    required bool value,
  }) async {
    if (_leaving) return;

    _begin(row);
    final asked = _asked[preference] = Object();
    setState(() {
      _saving++;
      _preferences = _preferences.copyWithPreference(preference, value);
    });
    try {
      await SettingsController.savePreferenceMutation.run(
        ref,
        (tx) async => tx
            .get(settingsControllerProvider.notifier)
            .savePreference(preference: preference, value: value),
      );
      _saved = _saved.copyWithPreference(preference, value);
    } on Object catch (error) {
      if (!mounted || _asked[preference] != asked) return;
      setState(() {
        _preferences = _preferences.copyWithPreference(
          preference,
          _saved.valueFor(preference),
        );
        _unsaved[row] = writeFailure(error);
      });
    } finally {
      if (mounted) setState(() => _saving--);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    if (_operationPending) return;

    _begin(SettingsKeys.deleteAccountRow);
    final AccountDeletionPreview? preview;
    try {
      preview = await SettingsController.previewAccountDeletionMutation.run(
        ref,
        (tx) async => tx
            .get(settingsControllerProvider.notifier)
            .previewAccountDeletion(),
      );
    } on Object {
      // The notice over the row says why.
      return;
    }
    if (!mounted) return;
    final confirmed = await confirmAccountDeletion(
      context: context,
      preview: preview,
      message: context.l10n.safetySettingsScreenMessageThisRemovesYourPublic,
    );
    if (!confirmed || !mounted || _operationPending) return;

    _begin(SettingsKeys.deleteAccountRow);
    SettingsController.requestAccountDeletionMutation
        .run(
          ref,
          (tx) async => tx
              .get(settingsControllerProvider.notifier)
              .requestAccountDeletion(),
        )
        .ignore();
  }

  void _signOut() {
    if (_operationPending) return;

    _begin(SettingsKeys.signOutButton);
    AuthSessionController.signOutMutation
        .run(
          ref,
          (tx) async =>
              tx.get(authSessionControllerProvider.notifier).signOut(),
        )
        .ignore();
  }

  void _openExternal(Key row, Uri uri) {
    unawaited(
      _launchExternalLink(
        row,
        () => ref.read(externalLinkControllerProvider).openExternal(uri),
      ),
    );
  }

  Future<void> _launchExternalLink(
    Key row,
    Future<bool> Function() launch,
  ) async {
    if (_operationPending) return;

    _begin(row);
    setState(() => _pendingExternalLink = row);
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
    setState(() => _linkFailed = true);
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
      _preferences = _saved = SettingsPreferenceValues.fromProfile(userProfile);
    }

    final preview = ref.watch(
      SettingsController.previewAccountDeletionMutation,
    );
    final deletion = ref.watch(
      SettingsController.requestAccountDeletionMutation,
    );
    final signOut = ref.watch(AuthSessionController.signOutMutation);
    final failed =
        failedMutationError(preview) ??
        failedMutationError(deletion) ??
        failedMutationError(signOut);
    final failedRow = signOut.hasError
        ? SettingsKeys.signOutButton
        : preview.hasError || deletion.hasError
        ? SettingsKeys.deleteAccountRow
        : _pressed;
    // Nobody knows yet whether an unconfirmed change went through.
    String say(String what, Object error) => isUnconfirmedWrite(error)
        ? appErrorMessage(error, l10n: l10n)
        : '$what ${appErrorMessage(error, l10n: l10n)}';
    final failure = _linkFailed
        ? l10n.safetySettingsScreenExternalLinkOpenFailed
        : failed == null
        ? null
        : say(
            signOut.hasError
                ? l10n.settingsNotSignedOut
                : l10n.settingsNotDeleted,
            failed,
          );
    final state = buildSettingsAccountState(
      profile: userProfileAsync,
      preferences: _preferences,
      blockedUsers: blockedUsersAsync,
      mutations: SettingsMutationState(
        savingPreference: _saving > 0,
        deletingAccount: preview.isPending || deletion.isPending,
        signingOut: signOut.isPending,
      ),
    );
    final operationPending =
        state.mutations.operationPending || _pendingExternalLink != null;
    VoidCallback open(String routeName) => () {
      if (!_operationPending) context.pushNamed(routeName);
    };
    List<CatchSettingsEntry> fallible(List<CatchSettingsEntry> rows) =>
        settingsRowsWithFailure(
          rows,
          {
            for (final MapEntry(key: row, value: error) in _unsaved.entries)
              row: say(l10n.settingsNotSaved, error),
            if (failure != null && failedRow != null) failedRow: failure,
          },
          // Deleting starts over with the check, and asks again before
          // anything goes.
          retries: {
            SettingsKeys.deleteAccountRow: CatchNoticeAction.reload(
              label: l10n.sharedActionTryAgain,
              onPressed: operationPending ? null : _confirmDeleteAccount,
            ),
          },
        );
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
              SettingsProfileStatus.error => CatchLocalizedErrorBanner(
                state.profile.error!,
                title: l10n.settingsAccountFailed,
                onRetry: retryAccount,
              ),
              SettingsProfileStatus.missing => CatchSection(
                children: [
                  CatchLinkRow(
                    key: SettingsKeys.setupRow,
                    title: l10n.safetySettingsScreenTitleAccountUnavailable,
                    support: l10n.safetySettingsScreenMessageSignOutAndSign,
                    onTap: () => unawaited(
                      openProfileToFinish(
                        context,
                        hasForm: ref
                            .read(guestFormCheckProvider)
                            .hasForm(ref.read(uidProvider).value),
                        from: Routes.settingsScreen.path,
                      ),
                    ),
                  ),
                ],
              ),
              _ => null,
            },
            groups: [
              CatchSettingsGroup(
                title: l10n.settingsNotificationsTitle,
                rows: fallible(
                  settingsNotificationRows(
                    l10n,
                    state,
                    onSave: _savePref,
                    onOpenWhatsApp: open(
                      Routes.messagingPermissionsScreen.name,
                    ),
                  ),
                ),
              ),
              CatchSettingsGroup(
                title: l10n.safetySettingsScreenTitlePrivacySafety,
                rows: fallible(
                  settingsPrivacyRows(
                    l10n,
                    state,
                    onSave: _savePref,
                    onOpenFilters: open(Routes.filtersScreen.name),
                    onOpenBlocked: open(Routes.blockedPeopleScreen.name),
                  ),
                ),
              ),
              CatchSettingsGroup(
                title: l10n.settingsHelpTitle,
                rows: fallible([
                  for (final (key, title, uri) in [
                    (
                      SettingsKeys.helpSupportRow,
                      l10n.safetySettingsScreenTitleHelpSupport,
                      AppConfig.helpUrl,
                    ),
                    (
                      SettingsKeys.termsRow,
                      l10n.safetySettingsScreenTitleTerms,
                      AppConfig.termsUrl,
                    ),
                    (
                      SettingsKeys.privacyPolicyRow,
                      l10n.safetySettingsScreenTitlePrivacyPolicy,
                      AppConfig.privacyPolicyUrl,
                    ),
                  ])
                    if (uri != null)
                      CatchLinkRow(
                        key: key,
                        title: title,
                        busy: _pendingExternalLink == key,
                        onTap: () => _openExternal(key, uri),
                      ),
                ]),
              ),
              CatchSettingsGroup(
                title: l10n.safetySettingsScreenTitleAccount,
                rows: fallible(
                  settingsAccountRows(
                    l10n,
                    state,
                    onLaunchAccess: open(Routes.launchAccessScreen.name),
                    onDeleteAccount: _confirmDeleteAccount,
                  ),
                ),
              ),
            ],
            leave: CatchSettingsLeave(
              buttonKey: SettingsKeys.signOutButton,
              label: l10n.safetySettingsScreenTitleLogOut,
              busy: state.mutations.signingOut,
              error: failedRow == SettingsKeys.signOutButton ? failure : null,
              onPressed: _signOut,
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
