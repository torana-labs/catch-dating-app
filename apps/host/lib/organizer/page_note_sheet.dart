import 'dart:async';

import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/organizer/page_notes_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A new note for the organizer's page: its words and whether it goes first.
/// Closes with true once the note is on the page; a refusal says what to
/// change and keeps what was typed.
class OrganizerPageNoteSheet extends ConsumerStatefulWidget {
  const OrganizerPageNoteSheet({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<OrganizerPageNoteSheet> createState() =>
      _OrganizerPageNoteSheetState();
}

class _OrganizerPageNoteSheetState
    extends ConsumerState<OrganizerPageNoteSheet> {
  final _text = TextEditingController();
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
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    try {
      await OrganizerPageNotesController.addMutation.run(
        ref,
        (tx) => tx
            .get(organizerPageNotesControllerProvider.notifier)
            .add(
              organizerId: widget.organizerId,
              requestId: _requestId,
              text: _text.text,
              pinned: _pinned,
            ),
      );
    } on Object {
      // The banner in the sheet says why.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final adding = ref.watch(OrganizerPageNotesController.addMutation);
    ref.listen(OrganizerPageNotesController.addMutation, (previous, next) {
      if ((previous?.isPending ?? false) && next.isSuccess) {
        Navigator.of(context).pop(true);
      }
    });
    return CatchSheet.standard(
      title: l10n.hostOrganizerPageNoteAdd,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('page-note-save'),
        role: CatchButtonEmphasis.commit,
        label: l10n.hostOrganizerPageNoteSave,
        status: adding.isPending
            ? CatchButtonStatus.loading
            : CatchButtonStatus.idle,
        onPressed: adding.isPending || _text.text.trim().isEmpty
            ? null
            : () => unawaited(_add()),
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('page-note-text'),
              copy: catchFieldCopy(l10n),
              title: l10n.hostOrganizerPageNoteField,
              contract: CatchContractConstraints
                  .manageOrganizerOwnerPageCallablePayloadText,
              controller: _text,
              placeholder: l10n.hostOrganizerPageNotePlaceholder,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              textCapitalization: TextCapitalization.sentences,
              minLines: 3,
              maxLines: 5,
              states: {if (adding.isPending) WidgetState.disabled},
              onChanged: (_) =>
                  setState(() => _requestId = hostEventRequestId()),
            ),
          ),
          CatchFieldLanes.single(
            child: CatchField.toggle(
              key: const ValueKey<String>('page-note-pin'),
              copy: catchFieldCopy(l10n),
              title: l10n.hostOrganizerPageNotePin,
              contract: CatchContractConstraints
                  .manageOrganizerOwnerPageCallablePayloadPinned,
              value: _pinned,
              onChanged: adding.isPending
                  ? null
                  : (pinned) => setState(() {
                      _pinned = pinned;
                      _requestId = hostEventRequestId();
                    }),
            ),
          ),
          if (adding.hasError)
            CatchBanner.error(
              message: mutationErrorMessage(
                adding,
                l10n: l10n,
                context: AppErrorContext.organizer,
              ),
            ),
        ],
      ),
    );
  }
}
