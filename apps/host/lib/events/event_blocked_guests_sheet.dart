import 'package:catch_host_app/events/guest_safety_commands_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Who the organizer has blocked from their events, each with Unblock.
/// The event's menu opens it.
Future<void> showHostBlockedGuestsSheet(
  BuildContext context, {
  required String organizerId,
}) {
  final l10n = context.l10n;
  final dates = DateFormat.yMMMd(
    Localizations.localeOf(context).toLanguageTag(),
  );
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        ref.listen(HostGuestSafetyCommands.letBackMutation, (previous, now) {
          if (previous?.isPending == true && now.isSuccess) {
            showCatchNotice(context, l10n.hostEventsGuestsLetBackDone);
          }
        });
        final blocks = ref.watch(organizerGuestBlocksProvider(organizerId));
        final lettingBack = ref.watch(HostGuestSafetyCommands.letBackMutation);

        void letBack(String uid) {
          if (ref.read(HostGuestSafetyCommands.letBackMutation).isPending) {
            return;
          }
          // A failure shows in the sheet, from the mutation.
          HostGuestSafetyCommands.letBackMutation
              .run(
                ref,
                (tx) => tx
                    .get(hostGuestSafetyCommandsProvider.notifier)
                    .letBack(organizerId: organizerId, uid: uid),
              )
              .ignore();
        }

        return CatchSheet.sections(
          [
            blocks.when(
              data: (blocks) => CatchSection(
                key: const ValueKey<String>('host-event-guests-blocked-list'),
                empty: l10n.hostEventsGuestsBlockedEmpty,
                children: [
                  for (final block in blocks)
                    CatchPersonRow(
                      key: ValueKey<String>('host-event-blocked-${block.uid}'),
                      name: block.displayName,
                      support: switch (block.createdAt) {
                        final createdAt? => l10n.hostEventsGuestsBlockedOn(
                          date: dates.format(createdAt),
                        ),
                        null => null,
                      },
                      action: CatchRowEndAction(
                        label: l10n.safetySettingsScreenLabelUnblock,
                        onPressed: () => letBack(block.uid),
                      ),
                    ),
                ],
              ),
              error: (_, _) => CatchErrorState(
                title: l10n.hostEventsGuestsBlockedErrorTitle,
                message: l10n.hostEventsErrorBody,
                retryLabel: l10n.hostEventsRetry,
                onRetry: () =>
                    ref.invalidate(organizerGuestBlocksProvider(organizerId)),
              ),
              loading: () => CatchSkeleton.content(
                enabled: true,
                child: CatchSection(
                  children: [
                    for (var row = 0; row < 2; row += 1)
                      CatchPersonRow(
                        name: CatchCopyScope.of(context).noName,
                        support: l10n.hostEventsGuestsBlockedOn(
                          date: dates.format(DateTime(2027)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          title: l10n.hostEventsGuestsBlockedLink,
          error: lettingBack.hasError
              ? mutationErrorMessage(
                  lettingBack,
                  l10n: l10n,
                  context: AppErrorContext.event,
                )
              : null,
          secondary: CatchDockAction(
            label: l10n.hostMessagesFilterDone,
            onPressed: () => Navigator.of(context).pop(),
          ),
        );
      },
    ),
  );
}
