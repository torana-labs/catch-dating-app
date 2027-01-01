import 'dart:async';

import 'package:catch_consumer_app/profile/widgets/inline_editor_save.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_tokens/catch_tokens.dart' show CatchFieldTokens;
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One prompt card: a question picked from a list, over its answer.
///
/// A pick saves at once, and the answer saves when it loses focus. A new prompt
/// is saved with its first answer, as one without an answer can't be kept.
class ProfileInlinePromptEntryEditor extends StatefulWidget {
  const ProfileInlinePromptEntryEditor({
    super.key,
    required this.currentAnswer,
    required this.promptIndex,
    required this.availablePromptIds,
    required this.fieldName,
    required this.isExpanded,
    required this.onTap,
    required this.onSaved,
    required this.saver,
    this.currentPromptId,
    this.isAddAffordance = false,
  });

  final String currentAnswer;
  final String? currentPromptId;
  final int promptIndex;
  final List<String> availablePromptIds;
  final String fieldName;
  final bool isExpanded;
  final bool isAddAffordance;
  final VoidCallback onTap;
  final InlineSaveCallback onSaved;
  final ProfileFieldSaver saver;

  @override
  State<ProfileInlinePromptEntryEditor> createState() =>
      _ProfileInlinePromptEntryEditorState();
}

class _ProfileInlinePromptEntryEditorState
    extends State<ProfileInlinePromptEntryEditor>
    with InlineSaveState<ProfileInlinePromptEntryEditor> {
  late String _answer = widget.currentAnswer;
  late String _selectedPromptId = _initialPromptId();
  String? _committedPromptId;
  String? _validationError;

  /// Typed in since it was last left, so a profile that arrives keeps out.
  bool _answerTouched = false;

  /// The answer last sent to the profile, or the one it has; null after a save
  /// that failed, so the same words go again.
  late String? _sentAnswer = normalizeProfilePromptAnswer(widget.currentAnswer);
  int _answersSaving = 0;
  bool _draftingNewPrompt = false;
  Object? _questionError;

  /// Why the answer in the box isn't saved. Another question picked after it
  /// doesn't take this away.
  Object? _answerError;
  Future<void> _saveTail = Future<void>.value();
  CatchFieldStatus _answerStatus = CatchFieldStatus.idle;
  Timer? _answerSavedTimer;

  @override
  void initState() {
    super.initState();
    _committedPromptId = widget.currentPromptId;
    _draftingNewPrompt = widget.isAddAffordance && widget.isExpanded;
  }

  @override
  void didUpdateWidget(covariant ProfileInlinePromptEntryEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isAddAffordance) {
      _draftingNewPrompt = false;
    } else if (widget.isExpanded) {
      _draftingNewPrompt = true;
    } else if (oldWidget.isExpanded && _answer.isEmpty) {
      _draftingNewPrompt = false;
    }
    // What is typed, on its way or not saved stays in the box.
    if (!_answerTouched &&
        _answersSaving == 0 &&
        _answerError == null &&
        (oldWidget.fieldName != widget.fieldName ||
            oldWidget.currentAnswer != widget.currentAnswer)) {
      _answer = widget.currentAnswer;
      _sentAnswer = normalizeProfilePromptAnswer(_answer);
    }
    if (oldWidget.fieldName != widget.fieldName ||
        oldWidget.currentPromptId != widget.currentPromptId ||
        !listEquals(oldWidget.availablePromptIds, widget.availablePromptIds)) {
      _selectedPromptId = _initialPromptId();
    }
    if (oldWidget.fieldName != widget.fieldName ||
        oldWidget.currentPromptId != widget.currentPromptId) {
      _committedPromptId = widget.currentPromptId;
    }
  }

  @override
  void dispose() {
    _answerSavedTimer?.cancel();
    super.dispose();
  }

  String _initialPromptId() {
    final currentPromptId = widget.currentPromptId;
    if (currentPromptId != null &&
        widget.availablePromptIds.contains(currentPromptId)) {
      return currentPromptId;
    }
    if (widget.availablePromptIds.isNotEmpty) {
      return widget.availablePromptIds.first;
    }
    return profilePromptCatalog.first.id;
  }

  void _typed(String answer) {
    _answerSavedTimer?.cancel();
    setState(() {
      _answer = answer;
      _answerTouched = true;
      _validationError = _questionError = _answerError = null;
      if (_answerStatus == CatchFieldStatus.saved) {
        _answerStatus = CatchFieldStatus.idle;
      }
    });
  }

  Future<void> _pickQuestion(String promptId) async {
    setState(() {
      _selectedPromptId = promptId;
      _questionError = null;
    });
    // A new prompt has nothing to save before its first answer.
    if (_committedPromptId == null &&
        _answerStatus != CatchFieldStatus.saving) {
      return;
    }

    final saved = await _enqueuePromptSave(
      question: true,
      save: () => saveWith(
        () => widget.saver.saveFieldsFromLatest((latest) {
          final current = normalizeProfilePromptAnswers(latest.profilePrompts);
          // A question save changes only the question. The answer comes from the
          // latest persisted prompt, never from what is being typed.
          final persistedAnswer = widget.promptIndex < current.length
              ? current[widget.promptIndex].answer
              : '';
          final updated = replaceProfilePromptAnswerAtIndex(
            current: current,
            index: widget.promptIndex,
            definition: profilePromptDefinition(promptId),
            answer: persistedAnswer,
          );
          if (listEquals(updated, current)) {
            return UpdateUserProfilePatch.raw(const {});
          }
          return UpdateUserProfilePatch(profilePrompts: updated);
        }),
      ),
    );
    if (!mounted) return;
    if (saved) {
      // Still null when the first answer of a new prompt failed before this.
      if (_committedPromptId != null) _committedPromptId = promptId;
    } else if (_selectedPromptId == promptId) {
      // The box shows what the profile has, and the error under it says why.
      setState(() => _selectedPromptId = _committedPromptId ?? promptId);
    }
  }

  Future<void> _saveAnswer() async {
    _answerTouched = false;
    final normalizedAnswer = normalizeProfilePromptAnswer(_answer);
    if (normalizedAnswer != _answer) {
      setState(() => _answer = normalizedAnswer);
    }
    final validationError = validateOptionalProfilePromptAnswer(
      normalizedAnswer,
    );
    if (validationError != null) {
      setState(() => _validationError = validationError);
      return;
    }

    if (_committedPromptId == widget.currentPromptId &&
        normalizedAnswer == _sentAnswer) {
      return;
    }

    if (_committedPromptId == null && normalizedAnswer.isEmpty) return;

    await _saveAnswerValue(normalizedAnswer);
  }

  Future<void> _saveAnswerValue(String normalizedAnswer) async {
    _answerSavedTimer?.cancel();
    setState(() {
      _questionError = _answerError = null;
      _answerStatus = CatchFieldStatus.saving;
      _sentAnswer = normalizedAnswer;
      _answersSaving++;
    });
    final isNewPrompt = _committedPromptId == null;
    final saved = await _enqueuePromptSave(
      question: false,
      save: () async {
        var promptId = _selectedPromptId;
        final saved = await saveWith(
          () => widget.saver.saveFieldsFromLatest((latest) {
            final current = normalizeProfilePromptAnswers(
              latest.profilePrompts,
            );
            // The saved question wins, so an answer that waited for a question
            // to save doesn't bring the old one back.
            if (widget.promptIndex < current.length) {
              promptId = current[widget.promptIndex].promptId;
            }
            final updated = replaceProfilePromptAnswerAtIndex(
              current: current,
              index: widget.promptIndex,
              definition: profilePromptDefinition(promptId),
              answer: normalizedAnswer,
            );
            if (listEquals(updated, current)) {
              return UpdateUserProfilePatch.raw(const {});
            }
            return UpdateUserProfilePatch(profilePrompts: updated);
          }),
        );
        if (saved) _committedPromptId = promptId;
        return saved;
      },
    );
    if (!mounted) return;
    _answersSaving--;
    // Newer words are on their way, and they say how it went.
    if (_answersSaving > 0) return;
    if (!saved || _answerTouched) {
      setState(() {
        if (!saved) _sentAnswer = null;
        _answerStatus = CatchFieldStatus.idle;
      });
    } else {
      _showAnswerSaved();
    }
    if (!saved) return;
    if (isNewPrompt) widget.onSaved();
  }

  Future<bool> _enqueuePromptSave({
    required bool question,
    required Future<bool> Function() save,
  }) {
    final queued = _saveTail.then((_) async {
      if (!mounted) return false;
      final saved = await save();
      question ? _questionError = saveError : _answerError = saveError;
      return saved;
    });
    _saveTail = queued.then<void>((_) {});
    return queued;
  }

  void _showAnswerSaved() {
    _answerSavedTimer?.cancel();
    _answerSavedTimer = Timer(CatchFieldTokens.savedStatusHold, () {
      if (mounted) setState(() => _answerStatus = CatchFieldStatus.idle);
    });
    setState(() => _answerStatus = CatchFieldStatus.saved);
  }

  String? _errorText(Object? error) {
    if (error == null) return null;
    return appErrorMessage(
      error,
      l10n: context.l10n,
      context: AppErrorContext.profile,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isAddAffordance && !_draftingNewPrompt) {
      return CatchSection(
        children: [
          CatchField.add(
            copy: catchFieldCopy(context.l10n),
            key: ValueKey('profile-prompt-add-${widget.promptIndex}'),
            icon: CatchIcons.create,
            title:
                context.l10n.userProfileInlineEditorPromptLabelAddAnotherPrompt,
            onTap: () {
              setState(() => _draftingNewPrompt = true);
              widget.onTap();
            },
          ),
        ],
      );
    }

    final selectedDefinition = profilePromptDefinition(_selectedPromptId);
    return CatchFormScope(
      limits: _limits,
      child: CatchSection(
        key: ValueKey('profile-prompt-card-${widget.promptIndex}'),
        children: [
          CatchChoiceField<String>(
            key: ValueKey('profile-prompt-question-${widget.promptIndex}'),
            label: context.l10n.userProfileInlineEditorPromptLabelPromptNumber(
              number: widget.promptIndex + 1,
            ),
            value: _selectedPromptId,
            options: [
              for (final promptId in widget.availablePromptIds)
                CatchSelectionMenuItem(
                  value: promptId,
                  label: profilePromptDefinition(promptId).title,
                ),
            ],
            onChanged: (promptId) {
              if (promptId != null) unawaited(_pickQuestion(promptId));
            },
            error: _errorText(_questionError),
          ),
          CatchTextField.paragraph(
            key: ValueKey('profile-prompt-answer-${widget.promptIndex}'),
            field: _PromptField.answer,
            label: context.l10n.userProfileInlineEditorPromptLabelAnswer,
            example: selectedDefinition.placeholder,
            value: _answer,
            onChanged: _typed,
            onLeave: () => unawaited(_saveAnswer()),
            status: _answerStatus,
            error: _validationError,
          ),
          // The answer saves when its field loses focus, so a failed save
          // needs a button of its own.
          if (_errorText(_answerError) case final error?)
            CatchNotice.inline(
              key: ValueKey('profile-prompt-not-saved-${widget.promptIndex}'),
              tone: CatchNoticeTone.danger,
              title: context.l10n.profileAnswerNotSaved,
              body: error,
              actions: [
                CatchNoticeAction(
                  label: context.l10n.sharedActionTryAgain,
                  onPressed: () => unawaited(_saveAnswer()),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

enum _PromptField { answer }

final _limits = {
  _PromptField.answer:
      CatchContractConstraints.profilePromptAnswerAnswer.limits.whenGiven,
};
