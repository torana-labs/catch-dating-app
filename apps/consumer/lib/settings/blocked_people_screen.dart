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
class BlockedPeopleScreen extends ConsumerWidget {
  const BlockedPeopleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    // Each person has an unblock of their own, so one never stands in for
    // another.
    final unblocking = {
      for (final row in state.rows)
        row.uid: ref.watch(SettingsController.unblockUserMutation(row.uid)),
    };
    final failed = unblocking.values
        .where((pressed) => pressed.hasError)
        .firstOrNull;

    void unblock(String uid) {
      final pressed = SettingsController.unblockUserMutation(uid);
      if (ref.read(pressed).isPending) return;
      // A failure shows above the list, from the mutation, until the next try.
      for (final MapEntry(key: other, value: state) in unblocking.entries) {
        if (state.hasError) {
          SettingsController.unblockUserMutation(other).reset(ref);
        }
      }
      pressed
          .run(
            ref,
            (tx) async => tx
                .get(settingsControllerProvider.notifier)
                .unblockUser(targetUserId: uid),
          )
          .then((_) {
            if (context.mounted) {
              showCatchNotice(context, l10n.safetyAccountUnblockedMessage);
            }
          })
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
            if (failed != null)
              CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                body: mutationErrorMessage(failed, l10n: l10n),
              ),
            CatchSection(
              children: [
                for (final row in rows)
                  CatchIndexRow(
                    key: row.uid.isEmpty
                        ? null
                        : SettingsKeys.unblockButton(row.uid),
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: row.name,
                      imageUrl: row.imageUrl,
                    ),
                    title: row.name,
                    subtitle: switch (row.source) {
                      'chat' => l10n.settingsBlockedFromChat,
                      'profile' ||
                      'cross_paths_profile' => l10n.settingsBlockedFromProfile,
                      _ => null,
                    },
                    onTap: null,
                    end: CatchRowEnd.action(
                      label: l10n.safetySettingsScreenLabelUnblock,
                      onPressed: unblocking[row.uid]?.isPending ?? false
                          ? null
                          : () => unblock(row.uid),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
