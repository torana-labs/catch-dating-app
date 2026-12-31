import 'dart:async';

import 'package:catch_host_app/events/guest_safety_commands_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Who the organizer has blocked from their events, each with Let them back.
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
        listenToCatchMutationErrors(
          context,
          ref,
          mutations: [HostGuestSafetyCommands.letBackMutation],
          errorContext: AppErrorContext.event,
        );
        final blocks = ref.watch(organizerGuestBlocksProvider(organizerId));
        final lettingBack = ref
            .watch(HostGuestSafetyCommands.letBackMutation)
            .isPending;
        Future<void> letBack(String uid) async {
          try {
            await HostGuestSafetyCommands.letBackMutation.run(
              ref,
              (tx) => tx
                  .get(hostGuestSafetyCommandsProvider.notifier)
                  .letBack(organizerId: organizerId, uid: uid),
            );
          } on Object {
            // The error notice for this mutation, set up above, says why.
            return;
          }
          if (context.mounted) {
            showCatchNotice(context, l10n.hostEventsGuestsLetBackDone);
          }
        }

        return CatchSheet.standard(
          title: l10n.hostEventsGuestsBlockedLink,
          child: blocks.when(
            data: (blocks) => CatchSection(
              key: const ValueKey<String>('host-event-guests-blocked-list'),
              empty: l10n.hostEventsGuestsBlockedEmpty,
              children: [
                for (final block in blocks)
                  CatchIndexRow(
                    key: ValueKey<String>('host-event-blocked-${block.uid}'),
                    title:
                        block.displayName ?? l10n.hostEventsGuestsBlockedNoName,
                    meta: switch (block.createdAt) {
                      final createdAt? => l10n.hostEventsGuestsBlockedOn(
                        date: dates.format(createdAt),
                      ),
                      null => null,
                    },
                    onTap: null,
                    end: CatchRowEnd.action(
                      label: l10n.safetySettingsScreenLabelUnblock,
                      semanticLabel: l10n.hostEventsGuestsLetBack,
                      onPressed: lettingBack
                          ? null
                          : () => unawaited(letBack(block.uid)),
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
            loading: () => const CatchLoadingIndicator(),
          ),
        );
      },
    ),
  );
}
