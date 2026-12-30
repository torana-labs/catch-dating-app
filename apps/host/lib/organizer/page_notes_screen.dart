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
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [OrganizerPageNotesController.changeMutation],
      errorContext: AppErrorContext.organizer,
    );
    final Widget body;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        errorTitle: context.l10n.loadFailedYourPage,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.has(OrganizerPermission.page)) {
      body = OrganizerLockedBody(
        member: member,
        permission: OrganizerPermission.page,
      );
    } else {
      body = CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        children: [
          OrganizerPageNotesSection(
            notes: organizerNotesInOrder(organizer.notes),
            busy: ref
                .watch(OrganizerPageNotesController.changeMutation)
                .isPending,
            onAdd: () => unawaited(_add(organizer)),
            onNote: (note) => unawaited(_options(organizer, note)),
          ),
        ],
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-page-notes-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.organizerPageNotes,
          back: CatchTopBarBack(
            label: l10n.hostOrganizerBack,
            onPressed: () => context.goNamed(
              Routes.hostOrganizerScreen.name,
              queryParameters: {
                'organizerId': ?(organizer?.id ?? initialOrganizerId),
              },
            ),
          ),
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
      builder: (context) => CatchSheet.standard(
        title: l10n.hostOrganizerPageNoteOptions,
        child: CatchStack(
          gap: CatchStackGap.none,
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
                onSelected: (value, _) => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    try {
      await OrganizerPageNotesController.changeMutation.run(ref, (tx) {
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
      // The mutation listener shows the error.
    }
  }
}

/// What a host picked for one note.
enum _NoteAction { pin, unpin, remove }
