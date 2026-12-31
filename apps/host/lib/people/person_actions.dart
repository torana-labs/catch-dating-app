import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/sends/manual_send_handoff.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_host_app/people/widgets/person_call_sheet.dart';
import 'package:catch_host_app/people/widgets/person_details_sheet.dart';
import 'package:catch_host_app/people/widgets/removed_people_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a note and adds it to the person's record.
Future<void> addHostPersonNote(
  BuildContext context,
  HostAudienceContactDetail detail,
) async {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.l10n;
  final body = await showCatchBottomSheet<String>(
    context: context,
    builder: (_) => HostPeopleTextSheet(
      title: l10n.hostPeopleAddNote,
      fieldTitle: l10n.hostPeopleNoteField,
      placeholder: l10n.hostPeopleNotesNote,
      saveLabel: l10n.hostPeopleAddNoteSave,
      maxLength: 2000,
      lines: 4,
    ),
  );
  if (body == null || !context.mounted) return;
  try {
    await HostPeopleCommands.noteMutation.run(
      container,
      (tx) => tx
          .get(hostPeopleCommandsProvider)
          .addNote(
            organizerId: detail.organizerId,
            contactId: detail.contactId,
            body: body,
          ),
    );
  } on Object {
    // The mutation is watched for errors, which the screen shows.
  }
}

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
      maxLength: 2000,
      lines: 4,
      onSave: (body) => _ran(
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
      onSave: (call) => _ran(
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

/// Opens the person's chat in the host's own WhatsApp, ready to type in.
/// Nothing is kept about it: only the host knows what they wrote.
Future<void> openHostPersonWhatsapp(
  BuildContext context,
  HostAudienceContactDetail detail,
) async {
  final number = hostPersonWhatsappNumber(detail);
  if (number == null) return;
  final links = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(externalLinkControllerProvider);
  var opened = false;
  try {
    opened = await links.openWhatsappChat(phoneE164: number);
  } on AppException {
    // Said below, like a phone that has no way to open it.
  }
  if (opened || !context.mounted) return;
  showCatchNotice(
    context,
    context.l10n.hostCustomersWhatsappOpenFailed,
    tone: CatchNoticeTone.danger,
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
      maxLength: 1000,
      lines: 4,
      onSave: (text) async {
        if (text != preparedText) {
          preparedText = text;
          requestId = newRequestId();
        }
        try {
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
          return true;
        } on Object {
          // The mutation is watched for errors, which the screen shows.
          return false;
        }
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
      onSave: (draft) => _ran(
        container,
        HostCustomersController.detailsMutation,
        (customers) => customers.mutateCustomer(
          organizerId: detail.organizerId,
          contactId: detail.contactId,
          expectedRevision: detail.revision,
          displayNameOverride: draft.name == detail.displayName
              ? null
              : draft.name,
          phoneE164: draft.phone,
          updatePhoneE164: draft.phone != detail.phoneE164,
          email: draft.email,
          updateEmail: draft.email != detail.email,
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
  final root = Navigator.of(context, rootNavigator: true).context;
  final uid = catchAsyncStateFromAsyncValue(container.read(uidProvider)).value;
  if (uid == null) return;
  final removed = await _ran(
    container,
    HostCustomersController.removeMutation,
    (customers) => customers.removeCustomer(
      key: (
        actorUid: uid,
        organizerId: detail.organizerId,
        contactId: detail.contactId,
      ),
      expectedRevision: detail.revision,
    ),
  );
  if (!removed) return;
  if (root.mounted) {
    showCatchNotice(
      root,
      context.l10n.hostPeopleRemoved(name: detail.displayName),
      tone: CatchNoticeTone.success,
    );
  }
  onRemoved();
}

/// Lists the people removed from People and restores the ones picked. The
/// sheet stays open, so a slip can be undone and more than one restored.
Future<void> showHostRemovedPeople(BuildContext context, String organizerId) {
  final container = ProviderScope.containerOf(context, listen: false);
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => Consumer(
      builder: (sheetContext, ref, _) {
        final removed = catchAsyncStateFromAsyncValue(
          ref.watch(hostRemovedPeopleProvider(organizerId)),
        );
        return HostRemovedPeopleSheet(
          removed: removed.value,
          failed: removed.hasError,
          restoring:
              removed.isLoading ||
              ref.watch(HostCustomersController.restoreMutation).isPending,
          onRetry: () => ref.invalidate(hostRemovedPeopleProvider(organizerId)),
          onRestore: (person) async {
            final restored = await _ran(
              container,
              HostCustomersController.restoreMutation,
              (customers) => customers.restoreCustomer(
                organizerId: organizerId,
                person: person,
              ),
            );
            if (!restored || !context.mounted) return;
            showCatchNotice(
              context,
              context.l10n.hostPeopleRestored(
                name:
                    person.displayName ?? context.l10n.hostPeopleRemovedNoName,
              ),
              tone: CatchNoticeTone.success,
            );
          },
        );
      },
    ),
  );
}

/// Runs [command] as [mutation] and says whether it worked. The page listens
/// to the mutation and shows why it did not.
Future<bool> _ran<T>(
  ProviderContainer container,
  Mutation<T> mutation,
  Future<T> Function(HostCustomersController customers) command,
) async {
  try {
    await mutation.run(
      container,
      (tx) => command(tx.get(hostCustomersControllerProvider)),
    );
    return true;
  } on Object {
    return false;
  }
}
