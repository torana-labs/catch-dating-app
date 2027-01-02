import 'dart:async';

import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/messages_screen.dart';
import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_host_app/people/person_actions.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/person_menu.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One person on a phone: who they are, their stats, the team's notes and
/// tags, and their nights with the organizer.
///
/// [HostPersonPageBody] has the page, [HostPersonPageMenu] the rest of what the
/// host can do with the person.
class HostPersonScreen extends ConsumerWidget {
  const HostPersonScreen({
    super.key,
    required this.organizerId,
    required this.contactId,
    this.onBack,
  });

  final String organizerId;
  final String contactId;

  /// Back to People; null pops the route.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CatchRoot(
    child: CatchScreen(
      key: const ValueKey<String>('host-person-screen'),
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        back: CatchTopBarBack(
          label: context.l10n.hostPeopleBackToPeople,
          onPressed: onBack,
        ),
        actions: [
          // A person this account may not read has nothing to act on.
          if (ref
                  .watch(hostPersonControllerProvider(organizerId, contactId))
                  .status !=
              HostPersonStatus.error)
            HostPersonPageMenu(
              organizerId: organizerId,
              contactId: contactId,
              onRemoved: () {
                // They may have left, or opened something over this page.
                if (!context.mounted ||
                    ModalRoute.isCurrentOf(context) != true) {
                  return;
                }
                if (onBack case final back?) return back();
                hostWorkspaceDone(context);
              },
            ),
        ],
      ),
      body: HostPersonPageBody(organizerId: organizerId, contactId: contactId),
    ),
  );
}

/// A person's page, on a phone or as the pane beside the People list: it
/// watches what the page reads and saves, and turns the body's callbacks into
/// the existing contact commands. What did not go through stands on the page,
/// for this person only.
class HostPersonPageBody extends ConsumerWidget {
  const HostPersonPageBody({
    super.key,
    required this.organizerId,
    required this.contactId,
    this.onRemoved,
  });

  final String organizerId;
  final String contactId;

  /// Draws the pane, with the person's menu in its header: what to do once
  /// they are removed.
  final VoidCallback? onRemoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(
      hostPersonControllerProvider(organizerId, contactId),
    );
    final detail = state.detail;
    // A new try of one thing takes down the failure of another.
    keepNewestMutationFailure(ref, [
      HostPeopleCommands.messageMutation(contactId),
      HostCustomersController.removeMutation(contactId),
      for (final merge in state.merges)
        HostDuplicateCommands.undoMutation(merge.mergeReceiptId),
    ]);
    return HostPersonBody(
      state: state,
      pane: onRemoved != null,
      attempts: ref.watch(hostPersonAttemptsProvider(organizerId, contactId)),
      menu: switch (onRemoved) {
        final onRemoved? => HostPersonPageMenu(
          organizerId: organizerId,
          contactId: contactId,
          onRemoved: onRemoved,
        ),
        null => null,
      },
      onEditNote: detail == null
          ? null
          : (note) => unawaited(editHostPersonNote(context, detail, note)),
      onEditTags: detail == null
          ? null
          : () => unawaited(editHostPersonTags(context, detail)),
      onUndoMerge: (merge) => unawaited(
        confirmUndoHostMerge(context, organizerId: organizerId, merge: merge),
      ),
      onMessage: () => unawaited(
        messageHostPerson(
          context,
          organizerId: organizerId,
          contactId: contactId,
        ),
      ),
      onAddTag: () {
        if (detail == null) return;
        unawaited(addHostPersonTag(context, detail));
      },
      onRetryHistory: () => ref
          .read(hostPersonReadActionsProvider)
          .retryHostPersonHistory(organizerId, contactId),
      onRetry: () => ref
          .read(hostPersonReadActionsProvider)
          .refreshHostPerson(organizerId, contactId),
    );
  }
}

/// [HostPersonMenu] for a person's page or pane.
class HostPersonPageMenu extends ConsumerWidget {
  const HostPersonPageMenu({
    super.key,
    required this.organizerId,
    required this.contactId,
    required this.onRemoved,
  });

  final String organizerId;
  final String contactId;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HostPersonMenu(
      detail: ref
          .watch(hostPersonControllerProvider(organizerId, contactId))
          .detail,
      contacts: ref.watch(
        hostCanProvider(organizerId, OrganizerPermission.contacts),
      ),
      removing: ref
          .watch(hostPersonAttemptsProvider(organizerId, contactId))
          .removing,
      onRemoved: onRemoved,
    );
  }
}

/// Opens the Catch conversation with a person: the existing
/// start-conversation command, then the conversation in Messages.
Future<void> messageHostPerson(
  BuildContext context, {
  required String organizerId,
  required String contactId,
}) async {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final root = Navigator.maybeOf(context, rootNavigator: true);
  try {
    final (
      :threadId,
      :eventId,
    ) = await HostPeopleCommands.messageMutation(contactId).run(container, (
      tx,
    ) async {
      final threadId = await tx
          .get(hostPeopleCommandsProvider)
          .startConversation(organizerId: organizerId, contactId: contactId);
      final match = await container.readFirstValue(
        matchStreamProvider(threadId).future,
      );
      return (threadId: threadId, eventId: match?.eventIds.lastOrNull);
    });
    if (!context.mounted) return;
    openHostConversation(
      context,
      organizerId: organizerId,
      threadId: threadId,
      beside: hostOpensBeside(context),
      scope: eventId == null
          ? const HostInboxScope.general()
          : HostInboxScope.event(eventId),
    );
  } on Object catch (error) {
    // Their page shows why, from the mutation.
    if (!context.mounted) {
      sayHostPeopleFailure(root, error, AppErrorContext.chat);
    }
  }
}
