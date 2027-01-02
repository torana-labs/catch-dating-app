import 'dart:async';

import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/page_note_screen.dart';
import 'package:catch_host_app/organizer/page_notes_controller.dart';
import 'package:catch_host_app/organizer/page_notes_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Notes: the short lines guests read on the organizer's page. Each change
/// goes to the page straight away; the organizer listener brings it back.
class OrganizerPageNotesScreen extends ConsumerStatefulWidget {
  const OrganizerPageNotesScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  ConsumerState<OrganizerPageNotesScreen> createState() =>
      _OrganizerPageNotesScreenState();
}

class _OrganizerPageNotesScreenState
    extends ConsumerState<OrganizerPageNotesScreen> {
  @override
  Widget build(BuildContext context) {
    final initialOrganizerId = widget.initialOrganizerId;
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: initialOrganizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.has(OrganizerPermission.page)) {
      body = OrganizerLockedBody(
        member: member,
        permission: OrganizerPermission.page,
      );
    } else {
      final notes = organizerNotesInOrder(organizer.notes);
      String? changing;
      final errors = <String, Object>{};
      keepNewestMutationFailure(ref, [
        for (final note in notes)
          OrganizerPageNotesController.changeMutation(note.id),
      ]);
      for (final note in notes) {
        final change = ref.watch(
          OrganizerPageNotesController.changeMutation(note.id),
        );
        if (change.isPending) changing = note.id;
        if (failedMutationError(change) case final error?) {
          errors[note.id] = error;
        }
      }
      body = AbsorbPointer(
        absorbing: changing != null,
        child: CatchPageBody.sections([
          OrganizerPageNotesSection(
            notes: notes,
            changing: changing,
            errors: errors,
            onNote: (note) => unawaited(_options(organizer, note)),
          ),
          CatchButton(
            key: const ValueKey<String>('page-notes-add'),
            label: l10n.hostOrganizerPageNoteAdd,
            variant: notes.isEmpty
                ? CatchButtonVariant.primary
                : CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: organizer.notes.length >= organizerNoteLimit
                ? null
                : () => unawaited(_add(organizer)),
          ),
        ]),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-page-notes-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.organizerPageNotes,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }

  Future<void> _add(Organizer organizer) async {
    final added = await Navigator.of(context).push<bool>(
      // page-route: in-place -- tells the list when the note is added, so it
      // has no link of its own.
      MaterialPageRoute<bool>(
        builder: (_) => OrganizerPageNoteScreen(organizerId: organizer.id),
      ),
    );
    if ((added ?? false) && mounted) {
      showCatchNotice(
        context,
        context.l10n.hostOrganizerPageNoteAdded,
        tone: CatchNoticeTone.success,
      );
    }
  }

  /// Pins a note, unpins it or takes it off the page.
  Future<void> _options(Organizer organizer, OrganizerNote note) async {
    final l10n = context.l10n;
    final action = await showCatchBottomSheet<_NoteAction>(
      context: context,
      builder: (sheetContext) => CatchSheet.sections([
        CatchSection(
          children: [
            for (final (action, label) in [
              if (note.pinned)
                (_NoteAction.unpin, l10n.hostOrganizerPageNoteUnpin)
              else
                (_NoteAction.pin, l10n.hostOrganizerPageNotePinAction),
              (_NoteAction.remove, l10n.hostOrganizerPageNoteRemove),
            ])
              CatchMenuRow<_NoteAction>.sheet(
                key: ValueKey<String>('page-notes-${action.name}'),
                item: CatchMenuItem<_NoteAction>(
                  value: action,
                  label: label,
                  danger: action == _NoteAction.remove,
                ),
                onSelected: (value, _) => Navigator.of(sheetContext).pop(value),
              ),
          ],
        ),
      ], title: l10n.hostOrganizerPageNoteOptions),
    );
    if (action == null || !mounted) return;
    try {
      await OrganizerPageNotesController.changeMutation(note.id).run(ref, (tx) {
        final notes = tx.get(organizerPageNotesControllerProvider.notifier);
        return action == _NoteAction.remove
            ? notes.remove(organizerId: organizer.id, noteId: note.id)
            : notes.pin(
                organizerId: organizer.id,
                noteId: note.id,
                pinned: action == _NoteAction.pin,
              );
      });
    } on Object {
      // The list says why over the note, from the mutation.
    }
  }
}

/// What a host picked for one note.
enum _NoteAction { pin, unpin, remove }
