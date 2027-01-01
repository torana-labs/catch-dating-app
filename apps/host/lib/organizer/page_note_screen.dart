import 'dart:async';

import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/organizer/page_notes_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A new note for the organizer's page: its words and whether it goes first.
/// Closes with true once the note is on the page; a refusal says what to
/// change and keeps what was typed.
class OrganizerPageNoteScreen extends ConsumerStatefulWidget {
  const OrganizerPageNoteScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<OrganizerPageNoteScreen> createState() =>
      _OrganizerPageNoteScreenState();
}

enum _NoteField { text }

final _limits = <Object, CatchFieldLimits>{
  _NoteField.text: CatchContractConstraints
      .manageOrganizerOwnerPageCallablePayloadText
      .limits,
};

class _OrganizerPageNoteScreenState
    extends ConsumerState<OrganizerPageNoteScreen>
    with FormDraftKeeping {
  String _text = '';
  bool _pinned = false;

  /// Kept while the note is unchanged, so trying again adds it once.
  String _requestId = hostEventRequestId();
  bool _didReset = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didReset) return;
    _didReset = true;
    OrganizerPageNotesController.addMutation.reset(ref);
  }

  @override
  Map<String, Object?>? get draftValues =>
      _text.trim().isEmpty ? null : {'text': _text, 'pin': _pinned};

  @override
  void restoreDraft(Map<String, Object?> values) => setState(() {
    if (values['text'] case final String text) _text = text;
    _pinned = values['pin'] == true;
  });

  Future<void> _add() async {
    final drop = dropDraft;
    try {
      await OrganizerPageNotesController.addMutation.run(
        ref,
        (tx) => tx
            .get(organizerPageNotesControllerProvider.notifier)
            .add(
              organizerId: widget.organizerId,
              requestId: _requestId,
              text: _text,
              pinned: _pinned,
            ),
      );
      await drop();
    } on Object {
      // The banner says why.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    watchDraft('page-note/${widget.organizerId}');
    final adding = ref.watch(OrganizerPageNotesController.addMutation);
    ref.listen(OrganizerPageNotesController.addMutation, (previous, next) {
      if ((previous?.isPending ?? false) && next.isSuccess) {
        hostWorkspaceDone(context, true);
      }
    });
    // Leaving while the note is on its way would hide whether it was added.
    return PopScope(
      canPop: !adding.isPending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('organizer-page-note-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.hostOrganizerPageNoteAdd,
            back: CatchTopBarBack(label: l10n.hostOrganizerBack),
          ),
          dock: CatchDock(
            primary: CatchDockAction(
              key: const ValueKey<String>('page-note-save'),
              label: l10n.hostOrganizerPageNoteSave,
              loading: adding.isPending,
              onPressed: _text.trim().isEmpty ? null : () => unawaited(_add()),
            ),
          ),
          body: CatchPageBody(
            child: CatchStack(
              gap: CatchStackGap.g16,
              children: [
                CatchFormScope(
                  limits: _limits,
                  child: CatchTextField.paragraph(
                    key: const ValueKey<String>('page-note-text'),
                    field: _NoteField.text,
                    label: l10n.hostOrganizerPageNoteField,
                    value: _text,
                    example: l10n.hostOrganizerPageNotePlaceholder,
                    lines: 4,
                    onChanged: adding.isPending
                        ? null
                        : (text) {
                            setState(() {
                              _text = text;
                              _requestId = hostEventRequestId();
                            });
                            keepDraft();
                          },
                  ),
                ),
                CatchSection(
                  children: [
                    CatchSettingRow(
                      key: const ValueKey<String>('page-note-pin'),
                      title: l10n.hostOrganizerPageNotePin,
                      contract: CatchContractConstraints
                          .manageOrganizerOwnerPageCallablePayloadPinned,
                      value: _pinned,
                      // While the note is on its way, a change would be lost.
                      onChanged: (pinned) {
                        if (adding.isPending) return;
                        setState(() {
                          _pinned = pinned;
                          _requestId = hostEventRequestId();
                        });
                        keepDraft();
                      },
                    ),
                  ],
                ),
                if (adding.hasError)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: mutationErrorMessage(
                      adding,
                      l10n: l10n,
                      context: AppErrorContext.organizer,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
