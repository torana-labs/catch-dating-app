import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/sends/manual_send_handoff.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_host_app/people/widgets/person_call_sheet.dart';
import 'package:catch_host_app/people/widgets/person_details_sheet.dart';
import 'package:catch_host_app/people/widgets/person_tags_sheet.dart';
import 'package:catch_host_app/people/widgets/removed_people_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a note and adds it to the person's record.
Future<void> addHostPersonNote(
  BuildContext context,
  HostAudienceContactDetail detail,
) {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.l10n;
  return showCatchBottomSheet<String>(
    context: context,
    builder: (_) => HostPeopleTextSheet(
      title: l10n.hostPeopleAddNote,
      fieldTitle: l10n.hostPeopleNoteField,
      placeholder: l10n.hostPeopleNotesNote,
      saveLabel: l10n.hostPeopleAddNoteSave,
      maxLength: _noteLength,
      lines: 4,
      onSave: (body) => HostPeopleCommands.noteMutation.run(
        container,
        (tx) => tx
            .get(hostPeopleCommandsProvider)
            .addNote(
              organizerId: detail.organizerId,
              contactId: detail.contactId,
              body: body,
            ),
      ),
    ),
  );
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
  await showCatchBottomSheet<String>(
    context: context,
    builder: (_) => HostPeopleTextSheet(
      title: l10n.hostPeopleAddTag,
      fieldTitle: l10n.hostPeopleTagField,
      saveLabel: l10n.hostPeopleAddTagSave,
      maxLength: CatchContractConstraints
          .mutateOrganizerContactCallablePayloadManualTagsItems
          .maxLength,
      onSave: (label) => _setTags(container, detail, {
        for (final tag in detail.manualTags) tag.label,
        label,
      }),
    ),
  );
}

/// Shows the person's tags to take some away.
Future<void> editHostPersonTags(
  BuildContext context,
  HostAudienceContactDetail detail,
) async {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  await showCatchBottomSheet<bool>(
    context: context,
    builder: (_) => HostPersonTagsSheet(
      tags: [for (final tag in detail.manualTags) tag.label],
      onSave: (labels) => _setTags(container, detail, labels),
    ),
  );
}

/// Makes [labels] all the tags the person has, fenced by their revision.
Future<void> _setTags(
  ProviderContainer container,
  HostAudienceContactDetail detail,
  Set<String> labels,
) => HostPeopleCommands.tagsMutation.run(
  container,
  (tx) => tx
      .get(hostPeopleCommandsProvider)
      .setTags(
        organizerId: detail.organizerId,
        contactId: detail.contactId,
        expectedRevision: detail.revision,
        labels: labels.toList(),
      ),
);

/// Changes [note], fenced by its revision. The sheet stays open until the
/// server has it.
Future<void> editHostPersonNote(
  BuildContext context,
  HostAudienceContactDetail detail,
  HostCustomerNote note,
) async {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.l10n;
  await showCatchBottomSheet<String>(
    context: context,
    builder: (_) => HostPeopleTextSheet(
      title: context.l10n.hostPeopleEditNote,
      fieldTitle: l10n.hostPeopleNoteField,
      placeholder: l10n.hostPeopleNotesNote,
      saveLabel: l10n.hostPeopleAddNoteSave,
      initialValue: note.body,
      maxLength: _noteLength,
      lines: 4,
      onSave: (body) => _run(
        container,
        HostCustomersController.noteEditMutation,
        (customers) => customers.editNote(
          organizerId: detail.organizerId,
          contactId: detail.contactId,
          note: note,
          body: body,
        ),
      ),
    ),
  );
}

/// Asks how a phone call went and logs it on the person's record.
Future<void> logHostPersonCall(
  BuildContext context,
  HostAudienceContactDetail detail,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final logged = await showCatchBottomSheet<bool>(
    context: context,
    builder: (_) => HostPersonCallSheet(
      onSave: (call) => _run(
        container,
        HostCustomersController.callMutation,
        (customers) => customers.recordOutreach(
          organizerId: detail.organizerId,
          contactId: detail.contactId,
          channel: HostCustomerOutreachChannel.phoneCall,
          outcome: call.outcome,
          note: call.note,
        ),
      ),
    ),
  );
  if (logged != true || !context.mounted) return;
  showCatchNotice(
    context,
    context.l10n.hostPeopleCallLogged,
    tone: CatchNoticeTone.success,
  );
}

/// Asks for a message, prepares it, then opens the sheet that sends it from
/// the host's own WhatsApp. The text sheet stays open until the message is
/// prepared; what is not sent waits in Sends.
Future<void> whatsappHostPersonByHand(
  BuildContext context,
  HostAudienceContactDetail detail,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final commands = container.read(hostAudienceControllerProvider);
  final links = container.read(externalLinkControllerProvider);
  final newRequestId = container.read(eventRepositoryProvider).generateId;
  // One id per wording, so a retry prepares the same message once.
  String? preparedText;
  String? requestId;
  HostManualSendTask? task;
  await showCatchBottomSheet<String>(
    context: context,
    builder: (_) => HostPeopleTextSheet(
      title: context.l10n.hostPeopleWhatsappByHand,
      fieldTitle: context.l10n.hostPeopleWhatsappByHandField,
      saveLabel: context.l10n.hostPeopleWhatsappByHandNext,
      maxLength: CatchContractConstraints
          .prepareOrganizerManualSendTaskCallablePayloadPrefillText
          .maxLength,
      lines: 4,
      onSave: (text) async {
        if (text != preparedText) {
          preparedText = text;
          requestId = newRequestId();
        }
        task = await HostAudienceController.prepareManualSendMutation.run(
          container,
          (tx) => tx
              .get(hostAudienceControllerProvider)
              .prepareManualSendTask(
                organizerId: detail.organizerId,
                contactId: detail.contactId,
                requestId: requestId!,
                prefillText: text,
              ),
        );
      },
    ),
  );
  final prepared = task;
  if (prepared == null || !context.mounted) return;
  await showHostManualSendSheet(
    context,
    commands: commands,
    links: links,
    task: prepared,
  );
}

/// Changes the name the team sees and, for a person with no account, their
/// number and email. Only what changed is sent. Without [contacts] the host
/// may not see how to reach them, so only the name can change.
Future<void> changeHostPersonDetails(
  BuildContext context,
  HostAudienceContactDetail detail, {
  required bool contacts,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  await showCatchBottomSheet<bool>(
    context: context,
    builder: (_) => HostPersonDetailsSheet(
      detail: detail,
      contacts: contacts,
      onSave: (details) => _run(
        container,
        HostCustomersController.detailsMutation,
        (customers) => customers.mutateCustomer(
          organizerId: detail.organizerId,
          contactId: detail.contactId,
          expectedRevision: detail.revision,
          displayNameOverride: details.name == detail.displayName
              ? null
              : details.name,
          phoneE164: details.phone,
          updatePhoneE164: details.phone != detail.phoneE164,
          email: details.email,
          updateEmail: details.email != detail.email,
        ),
      ),
    ),
  );
}

/// Says what removing the person does, then removes them and calls
/// [onRemoved], even when their page has already let go of [context].
Future<void> removeHostPerson(
  BuildContext context,
  HostAudienceContactDetail detail, {
  required VoidCallback onRemoved,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.l10n;
  final confirmed = await showCatchConfirmDialog(
    context: context,
    copy: catchDialogCopy(l10n),
    title: l10n.hostOrganizerTeamRemoveTitle(name: detail.displayName),
    message: context.l10n.hostPeopleRemoveBody,
    confirmLabel: l10n.hostOrganizerTeamRemove,
    danger: true,
  );
  if (confirmed != true || !context.mounted) return;
  final root = Navigator.of(context, rootNavigator: true);
  final uid = catchAsyncStateFromAsyncValue(container.read(uidProvider)).value;
  if (uid == null) return;
  try {
    await _run(
      container,
      HostCustomersController.removeMutation(detail.contactId),
      (customers) => customers.removeCustomer(
        key: (
          actorUid: uid,
          organizerId: detail.organizerId,
          contactId: detail.contactId,
        ),
        expectedRevision: detail.revision,
      ),
    );
  } on Object catch (error) {
    // Their page shows why, from the mutation.
    if (!context.mounted) {
      sayHostPeopleFailure(root, error, AppErrorContext.organizer);
    }
    return;
  }
  if (root.mounted) {
    showCatchNotice(
      root.context,
      l10n.hostPeopleRemoved(name: detail.displayName),
      tone: CatchNoticeTone.success,
    );
  }
  onRemoved();
}

/// Lists the people removed from People and restores the ones picked. The
/// sheet stays open, so a slip can be undone and more than one restored.
Future<void> showHostRemovedPeople(BuildContext context, String organizerId) {
  final l10n = context.l10n;
  // The sheet may be closed by the time a person is back, or is not.
  final page = Navigator.of(context, rootNavigator: true);
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final removed = catchAsyncStateFromAsyncValue(
          ref.watch(hostRemovedPeopleProvider(organizerId)),
        );
        // Each person has a restore of their own, so one never stands in for
        // another.
        final restoring = {
          for (final person
              in removed.value?.people ?? const <HostRemovedPerson>[])
            person.contactId: ref.watch(
              HostCustomersController.restoreMutation(person.contactId),
            ),
        };
        final failed = restoring.values
            .where((restoring) => restoring.hasError)
            .firstOrNull;

        Future<void> restore(HostRemovedPerson person) async {
          final mutation = HostCustomersController.restoreMutation(
            person.contactId,
          );
          if (ref.read(mutation).isPending) return;
          // A failure shows until the next try.
          for (final MapEntry(key: other, value: state) in restoring.entries) {
            if (state.hasError) {
              HostCustomersController.restoreMutation(other).reset(ref);
            }
          }
          await mutation.run(
            ref,
            (tx) => tx
                .get(hostCustomersControllerProvider)
                .restoreCustomer(organizerId: organizerId, person: person),
          );
          if (!page.mounted) return;
          final name = person.displayName?.trim() ?? '';
          showCatchNotice(
            page.context,
            name.isEmpty
                ? l10n.hostPeopleRestoredNoName
                : l10n.hostPeopleRestored(name: name),
            tone: CatchNoticeTone.success,
          );
        }

        return HostRemovedPeopleSheet(
          removed: removed.value,
          failed: removed.hasError,
          // Someone restored stays listed until the list is read again.
          restoring: {
            for (final MapEntry(key: contactId, value: state)
                in restoring.entries)
              if (state.isPending || (state.isSuccess && !removed.hasError))
                contactId,
          },
          error: failed != null
              ? mutationErrorMessage(
                  failed,
                  l10n: l10n,
                  context: AppErrorContext.organizer,
                )
              : null,
          onRetry: () => ref.invalidate(hostRemovedPeopleProvider(organizerId)),
          // A failure shows in the sheet, from the mutation.
          onRestore: (person) => unawaited(
            restore(person).onError((Object error, _) {
              if (context.mounted) return;
              sayHostPeopleFailure(page, error, AppErrorContext.organizer);
            }),
          ),
        );
      },
    ),
  );
}

/// The longest note the server keeps.
final _noteLength = CatchContractConstraints
    .createOrganizerContactNoteCallablePayloadBody
    .maxLength;

/// Runs [command] as [mutation].
Future<void> _run<T>(
  ProviderContainer container,
  Mutation<T> mutation,
  Future<T> Function(HostCustomersController customers) command,
) => mutation.run(
  container,
  (tx) => command(tx.get(hostCustomersControllerProvider)),
);
