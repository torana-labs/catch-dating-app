import 'dart:async';

import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/organizer/page_notes_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The typed field here whose length the server limits.
enum _PageNoteField { text }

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

  void _edit(VoidCallback change) {
    setState(() {
      change();
      _requestId = hostEventRequestId();
    });
    keepDraft();
  }

  static final _limits = <Object, CatchFieldLimits>{
    _PageNoteField.text: CatchContractConstraints
        .manageOrganizerOwnerPageCallablePayloadText
        .limits,
  };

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
            header: switch (failedMutationError(adding)) {
              final error? => CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.organizer,
              ),
              null => null,
            },
            primary: CatchDockAction(
              key: const ValueKey<String>('page-note-save'),
              label: l10n.hostOrganizerPageNoteSave,
              loading: adding.isPending,
              onPressed: _text.trim().isEmpty ? null : () => unawaited(_add()),
            ),
          ),
          body: AbsorbPointer(
            absorbing: adding.isPending,
            child: CatchFormScope(
              limits: _limits,
              child: CatchPageBody.sections([
                CatchTextField.paragraph(
                  key: const ValueKey<String>('page-note-text'),
                  field: _PageNoteField.text,
                  label: l10n.hostOrganizerPageNoteField,
                  example: l10n.hostOrganizerPageNotePlaceholder,
                  value: _text,
                  onChanged: (text) => _edit(() => _text = text),
                  lines: 4,
                ),
                CatchSection(
                  children: [
                    CatchSettingRow(
                      key: const ValueKey<String>('page-note-pin'),
                      title: l10n.hostOrganizerPageNotePin,
                      contract: CatchContractConstraints
                          .manageOrganizerOwnerPageCallablePayloadPinned,
                      value: _pinned,
                      onChanged: (pinned) => _edit(() => _pinned = pinned),
                    ),
                  ],
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
