import 'package:catch_consumer_app/settings/settings_account_state.dart';
import 'package:catch_consumer_app/settings/settings_account_view_model.dart';
import 'package:catch_consumer_app/settings/settings_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_profiles/data/public_profiles_lookup.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The people a guest blocked, each with the way to unblock them.
class BlockedPeopleScreen extends ConsumerStatefulWidget {
  const BlockedPeopleScreen({super.key});

  @override
  ConsumerState<BlockedPeopleScreen> createState() =>
      _BlockedPeopleScreenState();
}

class _BlockedPeopleScreenState extends ConsumerState<BlockedPeopleScreen> {
  /// Who was unblocked last; a failure stands over their row.
  String? _pressedUid;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final blocked = ref.watch(watchBlockedUsersProvider);
    final people =
        catchAsyncStateFromAsyncValue(blocked).value ?? const <BlockedUser>[];
    final profiles = people.isEmpty
        ? const AsyncData(<String, PublicProfile>{})
        : ref.watch(
            publicProfilesByIdsProvider(
              PublicProfilesQuery(people.map((person) => person.uid)),
            ),
          );
    final state = buildSettingsBlockedAccountsState(
      blockedUsers: blocked,
      blockedProfiles: profiles,
    );
    ref.listen(SettingsController.unblockUserMutation, (previous, current) {
      if (previous?.isPending == true && current.isSuccess) {
        showCatchNotice(context, l10n.safetyAccountUnblockedMessage);
      }
    });
    final unblocking = ref.watch(SettingsController.unblockUserMutation);

    void unblock(String uid) {
      if (ref.read(SettingsController.unblockUserMutation).isPending) return;
      setState(() => _pressedUid = uid);
      SettingsController.unblockUserMutation
          .run(
            ref,
            (tx) async => tx
                .get(settingsControllerProvider.notifier)
                .unblockUser(targetUserId: uid),
          )
          .ignore();
    }

    void retry() {
      ref.invalidate(watchBlockedUsersProvider);
      ref.invalidate(publicProfilesByIdsProvider);
    }

    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.safetySettingsScreenTitleBlockedUsers,
          back: CatchTopBarBack(label: l10n.youBack),
        ),
        body: CatchDataBody<List<SettingsBlockedAccountRow>>(
          lane: CatchPageBodySize.reading,
          data: switch (state.status) {
            SettingsBlockedAccountsStatus.loading => const CatchData.loading(),
            SettingsBlockedAccountsStatus.error => catchDataFailed(
              context,
              state.error!,
              failed: l10n.settingsBlockedFailed,
              onRetry: retry,
            ),
            SettingsBlockedAccountsStatus.empty => CatchData.empty(
              CatchEmptyState(
                icon: CatchIcons.people,
                title: l10n.settingsBlockedEmptyTitle,
                message: l10n.settingsBlockedEmptyBody,
              ),
            ),
            SettingsBlockedAccountsStatus.content => CatchData.ready(
              state.rows,
            ),
          },
          sample: const [
            SettingsBlockedAccountRow.sample(),
            SettingsBlockedAccountRow.sample(),
          ],
          sectionsBuilder: (rows) => [
            // Whoever it was about may be gone from the list, or the page may
            // have been left and opened again.
            if (unblocking.hasError &&
                !rows.any((row) => row.uid == _pressedUid))
              CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                body: mutationErrorMessage(unblocking, l10n: l10n),
              ),
            CatchSection(
              children: [
                for (final row in rows) ...[
                  if (unblocking.hasError && row.uid == _pressedUid)
                    CatchNotice.inline(
                      tone: CatchNoticeTone.danger,
                      body: mutationErrorMessage(unblocking, l10n: l10n),
                    ),
                  CatchPersonRow(
                    key: row.uid.isEmpty
                        ? null
                        : SettingsKeys.unblockButton(row.uid),
                    name: row.name,
                    imageUrl: row.imageUrl,
                    support: switch (row.source) {
                      'chat' => l10n.settingsBlockedFromChat,
                      'profile' ||
                      'cross_paths_profile' => l10n.settingsBlockedFromProfile,
                      _ => null,
                    },
                    action: CatchRowEndAction(
                      label: l10n.safetySettingsScreenLabelUnblock,
                      onPressed: unblocking.isPending && row.uid == _pressedUid
                          ? null
                          : () => unblock(row.uid),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
