import 'dart:async';

import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/person_actions.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_host_app/people/widgets/person_menu.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One person on a phone: who they are, their stats, the team's notes and
/// tags, and their nights with the organizer.
///
/// It watches [hostPersonControllerProvider] and turns the body's callbacks
/// into the existing contact commands: start a conversation, set the tags,
/// edit the note and undo a merge into the person. [HostPersonMenu] has the
/// rest.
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(
      hostPersonControllerProvider(organizerId, contactId),
    );
    final messaging = ref.watch(HostPeopleCommands.messageMutation).isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostPeopleCommands.messageMutation,
        HostPeopleCommands.noteMutation,
        HostAudienceController.prepareManualSendMutation,
        HostPeopleCommands.tagsMutation,
        HostDuplicateCommands.undoMutation,
        HostCustomersController.noteEditMutation,
        HostCustomersController.callMutation,
        HostCustomersController.detailsMutation,
        HostCustomersController.removeMutation,
      ],
      errorContext: AppErrorContext.organizer,
    );
    final undoing = ref.watch(HostDuplicateCommands.undoMutation).isPending;
    final removing = ref
        .watch(HostCustomersController.removeMutation)
        .isPending;
    final detail = state.detail;
    final contacts =
        detail == null ||
        ref.watch(
          hostCanProvider(detail.organizerId, OrganizerPermission.contacts),
        );
    final writes = ref.watch(
      hostCanProvider(organizerId, OrganizerPermission.messages),
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-person-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(
            label: l10n.hostPeopleBackToPeople,
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          actions: [
            // A person this account may not read has nothing to act on.
            if (state.status != HostPersonStatus.error)
              HostPersonMenu(
                detail: detail,
                contacts: contacts,
                removing: removing,
                onRemoved: () {
                  // They may have left, or opened something over this page.
                  if (!context.mounted ||
                      ModalRoute.isCurrentOf(context) != true) {
                    return;
                  }
                  if (onBack case final back?) return back();
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
        body: CatchPageBody(
          child: HostPersonBody(
            state: state,
            messaging: messaging,
            undoing: undoing,
            onEditNote: detail == null
                ? null
                : (note) =>
                      unawaited(editHostPersonNote(context, detail, note)),
            onUndoMerge: (merge) => unawaited(
              confirmUndoHostMerge(
                context,
                organizerId: organizerId,
                merge: merge,
              ),
            ),
            onMessage: () => unawaited(
              messageHostPerson(
                context,
                organizerId: organizerId,
                contactId: contactId,
              ),
            ),
            onWhatsapp:
                detail == null ||
                    !writes ||
                    hostPersonWhatsappNumber(detail) == null
                ? null
                : () => unawaited(openHostPersonWhatsapp(context, detail)),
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
          ),
        ),
      ),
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
  try {
    final matchId = await HostPeopleCommands.messageMutation.run(
      container,
      (tx) => tx
          .get(hostPeopleCommandsProvider)
          .startConversation(organizerId: organizerId, contactId: contactId),
    );
    final match = await container.readFirstValue(
      matchStreamProvider(matchId).future,
    );
    if (!context.mounted) return;
    final eventIds = match?.eventIds ?? const <String>[];
    context.goNamed(
      Routes.hostInboxScreen.name,
      queryParameters: {
        'organizerId': organizerId,
        'threadId': matchId,
        if (eventIds.isEmpty) 'scope': 'general' else 'eventId': eventIds.last,
      },
    );
  } on Object {
    // The mutation is watched for errors, which the screen shows.
  }
}

/// Asks for a tag and adds it to the person's tags.
Future<void> addHostPersonTag(
  BuildContext context,
  HostAudienceContactDetail detail,
) async {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.l10n;
  if (detail.manualTags.length >= HostPeopleCommands.tagLimit) {
    showCatchNotice(
      context,
      l10n.hostPeopleTagLimit(count: HostPeopleCommands.tagLimit),
      tone: CatchNoticeTone.warning,
    );
    return;
  }
  final label = await showCatchBottomSheet<String>(
    context: context,
    builder: (_) => HostPeopleTextSheet(
      title: l10n.hostPeopleAddTag,
      fieldTitle: l10n.hostPeopleTagField,
      saveLabel: l10n.hostPeopleAddTagSave,
      maxLength: 40,
    ),
  );
  if (label == null || !context.mounted) return;
  final labels = [
    for (final tag in detail.manualTags) tag.label,
    if (!detail.manualTags.any((tag) => tag.label == label)) label,
  ];
  try {
    await HostPeopleCommands.tagsMutation.run(
      container,
      (tx) => tx
          .get(hostPeopleCommandsProvider)
          .setTags(
            organizerId: detail.organizerId,
            contactId: detail.contactId,
            expectedRevision: detail.revision,
            labels: labels,
          ),
    );
  } on Object {
    // The mutation is watched for errors, which the screen shows.
  }
}
