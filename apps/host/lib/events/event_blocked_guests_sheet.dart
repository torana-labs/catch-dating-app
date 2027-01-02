import 'package:catch_host_app/events/guest_safety_commands_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who the organizer has blocked from their events, each with Unblock.
/// The event's menu opens it.
Future<void> showHostBlockedGuestsSheet(
  BuildContext context, {
  required String organizerId,
}) {
  final l10n = context.l10n;
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final blocks = catchAsyncStateFromAsyncValue(
          ref.watch(organizerGuestBlocksProvider(organizerId)),
        );
        final listed = blocks.value;
        // Each guest has an unblock of their own, so one never stands in for
        // another.
        final lettingBack = {
          for (final block in listed ?? const <OrganizerGuestBlock>[])
            block.uid: ref.watch(
              HostGuestSafetyCommands.letBackMutation(block.uid),
            ),
        };
        final failed = lettingBack.values
            .where((lettingBack) => lettingBack.hasError)
            .firstOrNull;

        void letBack(String uid) {
          final mutation = HostGuestSafetyCommands.letBackMutation(uid);
          if (ref.read(mutation).isPending) return;
          // A failure shows in the sheet, from the mutation, until the next
          // try.
          for (final MapEntry(key: other, value: state)
              in lettingBack.entries) {
            if (state.hasError) {
              HostGuestSafetyCommands.letBackMutation(other).reset(ref);
            }
          }
          mutation
              .run(
                ref,
                (tx) => tx
                    .get(hostGuestSafetyCommandsProvider.notifier)
                    .letBack(organizerId: organizerId, uid: uid),
              )
              .then((_) {
                if (context.mounted) {
                  showCatchNotice(context, l10n.hostEventsGuestsLetBackDone);
                }
              })
              .ignore();
        }

        return CatchSheet.sections(
          [
            CatchSection(
              key: const ValueKey<String>('host-event-guests-blocked-list'),
              empty: listed == null ? null : l10n.hostEventsGuestsBlockedEmpty,
              more: blocks.error != null
                  ? CatchSectionMore(
                      label: l10n.hostEventsRetry,
                      error: l10n.hostEventsGuestsBlockedErrorTitle,
                      onPressed: () => _retryList(ref, organizerId),
                    )
                  : listed == null
                  ? CatchSectionMore(
                      label: l10n.hostEventsStillLoading,
                      status: CatchButtonStatus.loading,
                      onPressed: () {},
                    )
                  : null,
              children: [
                for (final block in listed ?? const <OrganizerGuestBlock>[])
                  CatchPersonRow(
                    key: ValueKey<String>('host-event-blocked-${block.uid}'),
                    name: block.displayName,
                    support: switch (block.createdAt) {
                      final createdAt? => l10n.hostEventsGuestsBlockedOn(
                        date: AppTimeFormatters.monthDayYear(createdAt),
                      ),
                      null => null,
                    },
                    action: CatchRowEndAction(
                      label: l10n.safetySettingsScreenLabelUnblock,
                      busy: lettingBack[block.uid]?.isPending ?? false,
                      onPressed: () => letBack(block.uid),
                    ),
                  ),
              ],
            ),
          ],
          title: l10n.hostEventsGuestsBlockedLink,
          error: failed != null
              ? mutationErrorMessage(
                  failed,
                  l10n: l10n,
                  context: AppErrorContext.event,
                )
              : null,
          secondary: CatchDockAction(
            label: l10n.sharedActionDone,
            onPressed: () => Navigator.of(context).pop(),
          ),
        );
      },
    ),
  );
}

void _retryList(WidgetRef ref, String organizerId) =>
    ref.invalidate(organizerGuestBlocksProvider(organizerId));
