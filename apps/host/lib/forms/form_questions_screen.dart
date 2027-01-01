import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/forms/form_question_sheet.dart';
import 'package:catch_host_app/forms/form_questions_body.dart';
import 'package:catch_host_app/forms/form_questions_state.dart';
import 'package:catch_host_app/forms/form_section_sheet.dart';
import 'package:catch_host_app/forms/form_settings_body.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A form's questions under their sections, each opening its sheet, with Add
/// question per section, each section's sheet (title, move, remove), Add
/// section, Save questions and Discard.
///
/// Every edit goes through the form editor controller, which keeps the
/// draft and saves it; Save questions saves now, Discard undoes this
/// visit's edits, Undo and Redo step through them one at a time, and
/// Preview opens the form as people see it. When the form changed elsewhere,
/// Reload reads it again.
class HostFormQuestionsScreen extends ConsumerStatefulWidget {
  const HostFormQuestionsScreen({
    super.key,
    required this.organizerId,
    required this.formId,
  });

  final String organizerId;
  final String formId;

  @override
  ConsumerState<HostFormQuestionsScreen> createState() =>
      _HostFormQuestionsScreenState();
}

class _HostFormQuestionsScreenState
    extends ConsumerState<HostFormQuestionsScreen> {
  /// Save was pressed and the draft is still not saved.
  bool _unsaved = false;

  HostFormEditorController get _editor => ref.read(
    hostFormEditorControllerProvider(
      widget.organizerId,
      widget.formId,
    ).notifier,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final actor = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = actor.isSettledData ? actor.value : null;
    final value = catchAsyncStateFromAsyncValue(
      ref.watch(
        hostFormEditorControllerProvider(widget.organizerId, widget.formId),
      ),
    );
    final editor = value.isSettledData && _editor.editorBoundTo(uid)
        ? value.value
        : null;
    final state = editor == null
        ? const HostFormQuestionsState.loading()
        : HostFormQuestionsState(
            status: HostFormQuestionsStatus.content,
            questions: HostFormQuestionsState.slots(editor.editor.definition),
            save: switch (editor.saveState) {
              HostFormSaveState.saved => HostFormQuestionsSave.saved,
              HostFormSaveState.dirty => HostFormQuestionsSave.unsaved,
              HostFormSaveState.saving => HostFormQuestionsSave.saving,
              HostFormSaveState.conflict => HostFormQuestionsSave.conflict,
              HostFormSaveState.failed => HostFormQuestionsSave.failed,
            },
            sections: HostFormQuestionsState.sectionsOf(
              editor.editor.definition,
            ),
            issues: [
              for (final issue in editor.editor.validationIssues) issue.message,
            ],
            blocked: editor.hasBlockingValidationErrors,
          );
    final body = value.hasError && editor == null
        ? CatchLocalizedErrorState(
            value.error!,
            title: l10n.hostFormLoadFailed,
            context: AppErrorContext.forms,
            onRetry: _editor.reload,
          )
        : HostFormQuestionsBody(
            state: state,
            onOpen: (slot) => _openQuestion(slot.question.questionId),
            onAdd: _add,
            onEditSection: (sectionId) => showHostFormSectionSheet(
              context,
              organizerId: widget.organizerId,
              formId: widget.formId,
              sectionId: sectionId,
            ),
            onAddSection: _editor.addSection,
            onReload: _editor.reload,
            showConflict: !_unsaved,
          );
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostFormsQuestionsTitle,
          kicker: editor?.editor.definition.title,
          back: CatchTopBarBack(label: l10n.hostFormsBack),
          actions: [
            if (editor != null && (editor.canUndo || editor.canRedo)) ...[
              CatchIconAction.toolbar(
                key: const ValueKey<String>('host-form-questions-undo'),
                icon: CatchIcons.undo,
                tooltip: l10n.hostFormUndo,
                onPressed: editor.canUndo ? _editor.undo : null,
              ),
              CatchIconAction.toolbar(
                key: const ValueKey<String>('host-form-questions-redo'),
                icon: CatchIcons.redo,
                tooltip: l10n.hostFormRedo,
                onPressed: editor.canRedo ? _editor.redo : null,
              ),
            ],
          ],
          action: CatchTopBarAction(
            label: l10n.hostFormsPreview,
            onPressed: editor == null
                ? null
                : () => context.pushNamed(
                    Routes.hostFormPreviewScreen.name,
                    pathParameters: {'formId': widget.formId},
                    queryParameters: {'organizerId': widget.organizerId},
                  ),
          ),
        ),
        body: body,
        dock: editor == null
            ? null
            : CatchDock(
                header: switch (state.save) {
                  HostFormQuestionsSave.failed => CatchNotice.inline(
                    body: l10n.hostFormsQuestionsSaveFailed,
                    tone: CatchNoticeTone.danger,
                  ),
                  HostFormQuestionsSave.conflict when _unsaved =>
                    HostFormConflictNotice(onReload: _editor.reload),
                  _ => null,
                },
                // Every change saves by itself while the next one is made.
                pageWaits: false,
                primary: CatchDockAction(
                  label: l10n.hostFormsQuestionsSave,
                  loading: state.save == HostFormQuestionsSave.saving,
                  onPressed: _save,
                ),
                secondary: CatchDockAction(
                  label: l10n.hostFormsQuestionsDiscard,
                  onPressed: editor.canUndo ? _discard : null,
                ),
              ),
      ),
    );
  }

  Future<void> _openQuestion(String questionId) => showHostFormQuestionSheet(
    context,
    organizerId: widget.organizerId,
    formId: widget.formId,
    questionId: questionId,
  );

  /// Adds a question of a kind picked first to the section at [sectionIndex],
  /// then opens it.
  Future<void> _add(int sectionIndex) async {
    final kind = await showHostFormKindPicker(context);
    if (kind == null || !mounted) return;
    _editor.addQuestion(sectionIndex, kind);
    final added = ref
        .read(
          hostFormEditorControllerProvider(widget.organizerId, widget.formId),
        )
        .asData
        ?.value
        .editor
        .definition
        .sections
        .elementAtOrNull(sectionIndex)
        ?.questions
        .lastOrNull;
    if (added != null) await _openQuestion(added.questionId);
  }

  Future<void> _save() async {
    final saved = await _editor.saveNow();
    if (!mounted) return;
    setState(() => _unsaved = !saved);
    if (saved) showCatchNotice(context, context.l10n.hostFormsQuestionsSaved);
  }

  void _discard() {
    final provider = hostFormEditorControllerProvider(
      widget.organizerId,
      widget.formId,
    );
    // The undo history holds only this editor's edits, at most fifty; undo
    // every one.
    for (
      var step = 0;
      step < _undoLimit && (ref.read(provider).asData?.value.canUndo ?? false);
      step++
    ) {
      _editor.undo();
    }
  }

  /// The editor keeps this many undo steps.
  static const _undoLimit = 50;
}
