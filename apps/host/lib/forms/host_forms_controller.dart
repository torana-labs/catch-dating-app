import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_conversion.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_logic.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_section.dart';
import 'package:catch_forms/domain/forms/host_form_share.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_form_target_controller.dart';
part 'host_forms_directory_controller.dart';
part 'host_forms_controller.g.dart';
part 'host_forms_directory_state.dart';

typedef HostFormAccountDirectoryScope = ({
  String uid,
  int accountGeneration,
  HostFormListRequest request,
});

/// The actor is part of this generated family's identity. It forces a fresh
/// manager read before a newly signed-in account can see directory rows.
@riverpod
Future<HostFormsDirectoryState> hostFormsAccountDirectory(
  Ref ref,
  HostFormAccountDirectoryScope scope,
) {
  final fresh = ref.refresh(
    hostFormsDirectoryControllerProvider(scope.request).future,
  );
  // Keep the source family alive until its fresh read settles.
  ref.listen(hostFormsDirectoryControllerProvider(scope.request), (_, _) {});
  return fresh;
}

enum HostFormSaveState { saved, dirty, saving, conflict, failed }

@immutable
class HostFormEditorState {
  const HostFormEditorState({
    required this.editor,
    this.saveState = HostFormSaveState.saved,
    this.operationInProgress = false,
    this.canUndo = false,
    this.canRedo = false,
    this.error,
  });

  final HostFormEditor editor;
  final HostFormSaveState saveState;
  final bool operationInProgress;
  final bool canUndo;
  final bool canRedo;
  final Object? error;

  bool get hasBlockingValidationErrors => editor.validationIssues.any(
    (issue) => issue.severity == HostFormValidationSeverity.error,
  );

  HostFormEditorState copyWith({
    HostFormEditor? editor,
    HostFormSaveState? saveState,
    bool? operationInProgress,
    bool? canUndo,
    bool? canRedo,
    Object? error,
    bool clearError = false,
  }) => HostFormEditorState(
    editor: editor ?? this.editor,
    saveState: saveState ?? this.saveState,
    operationInProgress: operationInProgress ?? this.operationInProgress,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    error: clearError ? null : error ?? this.error,
  );
}

@riverpod
class HostFormEditorController extends _$HostFormEditorController
    with _HostFormEditorTargetMixin {
  @override
  int _generation = 0;
  int _idCounter = 0;

  /// The field last typed in; null after any other edit.
  String? _typed;
  final List<HostFormDefinition> _undoStack = [];
  final List<HostFormDefinition> _redoStack = [];

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) async {
    ref.onDispose(() => _saveTimer?.cancel());
    _saveTimer?.cancel();
    final buildSerial = ++_reloadSerial;
    _generation++;
    _targetMutationAccountId = null;
    _editorAccountId = null;
    _forgetEdits();
    // Watching the UID rebuilds the editor when the signed-in account changes.
    final accountId = _watchedAccountId();
    if (accountId == null) throw StateError('The Host account is not ready.');
    if (!await _awaitSaveIdle(buildSerial) ||
        _settledAccountId() != accountId) {
      throw StateError('The Host account changed while loading the form.');
    }
    final editor = await ref
        .read(hostFormsRepositoryProvider)
        .getEditor(organizerId: organizerId, formId: formId);
    if (!ref.mounted ||
        buildSerial != _reloadSerial ||
        _settledAccountId() != accountId) {
      throw StateError('The Host account changed while loading the form.');
    }
    _editorAccountId = accountId;
    return HostFormEditorState(editor: editor);
  }

  void updateMessagingConsent({
    bool? organizerWhatsapp,
    bool? catchWhatsapp,
    bool? organizerOperationsWhatsapp,
    bool? organizerMarketingWhatsapp,
    bool? catchMarketingWhatsapp,
  }) => _mutate(
    (definition) => definition.withMessagingConsent(
      organizerWhatsapp: organizerWhatsapp,
      catchWhatsapp: catchWhatsapp,
      organizerOperationsWhatsapp: organizerOperationsWhatsapp,
      organizerMarketingWhatsapp: organizerMarketingWhatsapp,
      catchMarketingWhatsapp: catchMarketingWhatsapp,
    ),
  );

  void updatePayment(HostFormPayment? payment) =>
      _mutate((definition) => definition.withPayment(payment));

  void updateEventProfileEnabled(bool enabled) =>
      _mutate((definition) => definition.withEventProfileEnabled(enabled));

  void updateMetadata({
    String? title,
    String? description,
    bool clearDescription = false,
    HostFormPurpose? purpose,
    HostFormIdentityPolicy? identityPolicy,
    String? completionTitle,
    String? completionMessage,
    bool clearCompletionMessage = false,
    HostFormCompletionAction? completionAction,
    String? completionActionLabel,
    bool clearCompletionActionLabel = false,
    String? completionActionUrl,
    bool clearCompletionActionUrl = false,
    HostFormAppearancePreset? appearancePreset,
    String? activityKind,
    bool clearActivityKind = false,
    DateTime? opensAt,
    bool setOpensAt = false,
    DateTime? closesAt,
    bool setClosesAt = false,
    int? responseLimit,
    bool setResponseLimit = false,
    String? closedMessage,
    bool clearClosedMessage = false,
    String? consentCopy,
    String? consentVersion,
    String? retentionCopy,
  }) => _mutate(
    (definition) => definition.copyWith(
      title: title,
      description: description,
      clearDescription: clearDescription,
      purpose: purpose,
      identityPolicy: identityPolicy,
      completionTitle: completionTitle,
      completionMessage: completionMessage,
      clearCompletionMessage: clearCompletionMessage,
      completionAction: completionAction,
      completionActionLabel: completionActionLabel,
      clearCompletionActionLabel: clearCompletionActionLabel,
      completionActionUrl: completionActionUrl,
      clearCompletionActionUrl: clearCompletionActionUrl,
      appearancePreset: appearancePreset,
      activityKind: activityKind,
      clearActivityKind: clearActivityKind,
      opensAt: opensAt,
      setOpensAt: setOpensAt,
      closesAt: closesAt,
      setClosesAt: setClosesAt,
      responseLimit: responseLimit,
      setResponseLimit: setResponseLimit,
      closedMessage: closedMessage,
      clearClosedMessage: clearClosedMessage,
      consentCopy: consentCopy,
      consentVersion: consentVersion,
      retentionCopy: retentionCopy,
    ),
    typed: [
      if (title != null) 'title',
      if (description != null || clearDescription) 'description',
      if (completionTitle != null) 'completionTitle',
      if (completionMessage != null || clearCompletionMessage)
        'completionMessage',
      // The next action clears the label and link it has no use for.
      if (completionAction == null) ...[
        if (completionActionLabel != null || clearCompletionActionLabel)
          'completionActionLabel',
        if (completionActionUrl != null || clearCompletionActionUrl)
          'completionActionUrl',
      ],
      if (activityKind != null || clearActivityKind) 'activityKind',
      if (setResponseLimit) 'responseLimit',
      if (closedMessage != null || clearClosedMessage) 'closedMessage',
      if (consentCopy != null) 'consentCopy',
      if (consentVersion != null) 'consentVersion',
      if (retentionCopy != null) 'retentionCopy',
    ].join(),
  );

  void updateSection(
    int sectionIndex, {
    String? title,
    String? description,
    bool clearDescription = false,
    bool? pageBreak,
  }) => _mutate((definition) {
    final section = definition.sections[sectionIndex].copyWith(
      title: title,
      description: description,
      clearDescription: clearDescription,
      pageBreak: pageBreak,
    );
    return definition.replaceSection(sectionIndex, section);
  }, typed: title == null ? null : 'section/$sectionIndex');

  void addSection() => _mutate(
    (definition) => definition.addSection(
      HostFormSection.create(sectionId: _newId('section')),
    ),
  );

  void removeSection(int sectionIndex) =>
      _mutate((definition) => definition.removeSection(sectionIndex));

  void moveSection(int sectionIndex, int delta) => _mutate((definition) {
    final target = (sectionIndex + delta)
        .clamp(0, definition.sections.length - 1)
        .toInt();
    if (target == sectionIndex) return definition;
    return definition.moveSection(sectionIndex, target);
  });

  void addQuestion(int sectionIndex, HostFormQuestionKind kind) =>
      _mutate((definition) {
        final section = definition.sections[sectionIndex].addQuestion(
          HostFormQuestion.create(questionId: _newId('question'), kind: kind),
        );
        return definition.replaceSection(sectionIndex, section);
      });

  void updateQuestion(
    int sectionIndex,
    int questionIndex, {
    String? label,
    String? helpText,
    bool clearHelpText = false,
    HostFormQuestionKind? kind,
    bool? required,
    String? canonicalFieldId,
    bool clearCanonicalField = false,
    HostFormPrivacyClass? privacyClass,
    HostFormPrefillPolicy? prefillPolicy,
    HostFormPresentation? hostPresentation,
    HostFormAnswerDestination? answerDestination,
    bool? eventProfileAudience,
    bool? usedForGrouping,
    bool? allowsOther,
    HostFormQuestionValidation? validation,
  }) => _mutate(
    (definition) {
      final currentSection = definition.sections[sectionIndex];
      final question = currentSection.questions[questionIndex].copyWith(
        label: label,
        helpText: helpText,
        clearHelpText: clearHelpText,
        kind: kind,
        required: required,
        canonicalFieldId: canonicalFieldId,
        clearCanonicalField: clearCanonicalField,
        privacyClass: privacyClass,
        prefillPolicy: prefillPolicy,
        hostPresentation: hostPresentation,
        answerDestination: answerDestination,
        eventProfileAudience: eventProfileAudience,
        usedForGrouping: usedForGrouping,
        allowsOther: allowsOther,
        validation: validation,
      );
      final section = currentSection.replaceQuestion(questionIndex, question);
      final updated = definition.replaceSection(sectionIndex, section);
      return eventProfileAudience == true && !updated.eventProfileEnabled
          ? updated.withEventProfileEnabled(true)
          : updated;
    },
    typed: _typedQuestion(
      sectionIndex,
      questionIndex,
      label: label,
      helpText: helpText,
      clearHelpText: clearHelpText,
      validation: validation,
    ),
  );

  /// What an edit to a question types in: its wording, its help or one of its
  /// answer rules; null for anything else.
  String? _typedQuestion(
    int sectionIndex,
    int questionIndex, {
    required String? label,
    required String? helpText,
    required bool clearHelpText,
    required HostFormQuestionValidation? validation,
  }) {
    final before = state
        .asData
        ?.value
        .editor
        .definition
        .sections[sectionIndex]
        .questions[questionIndex]
        .validation
        .toJson();
    final field = label != null
        ? 'label'
        : helpText != null || clearHelpText
        ? 'help'
        : validation
              ?.toJson()
              .entries
              .where((rule) => '${rule.value}' != '${before?[rule.key]}')
              .map((rule) => rule.key)
              .firstOrNull;
    return field == null || field == 'patternPreset'
        ? null
        : 'question/$sectionIndex/$questionIndex/$field';
  }

  void removeQuestion(int sectionIndex, int questionIndex) =>
      _mutate((definition) {
        final section = definition.sections[sectionIndex].removeQuestion(
          questionIndex,
        );
        return definition.replaceSection(sectionIndex, section);
      });

  void moveQuestion(int sectionIndex, int questionIndex, int delta) =>
      _mutate((definition) {
        final currentSection = definition.sections[sectionIndex];
        final target = (questionIndex + delta)
            .clamp(0, currentSection.questions.length - 1)
            .toInt();
        if (target == questionIndex) return definition;
        return definition.replaceSection(
          sectionIndex,
          currentSection.moveQuestion(questionIndex, target),
        );
      });

  void moveQuestionToSection({
    required String questionId,
    required int targetSectionIndex,
  }) => _mutate((definition) {
    final sourceSectionIndex = definition.sections.indexWhere(
      (section) => section.questions.any(
        (question) => question.questionId == questionId,
      ),
    );
    if (sourceSectionIndex < 0 ||
        sourceSectionIndex == targetSectionIndex ||
        targetSectionIndex < 0 ||
        targetSectionIndex >= definition.sections.length) {
      return definition;
    }
    final questionIndex = definition.sections[sourceSectionIndex].questions
        .indexWhere((question) => question.questionId == questionId);
    return definition.moveQuestionToSection(
      sourceSectionIndex: sourceSectionIndex,
      questionIndex: questionIndex,
      targetSectionIndex: targetSectionIndex,
    );
  });

  void updateOption(
    int sectionIndex,
    int questionIndex,
    int optionIndex, {
    String? label,
  }) => _mutate((definition) {
    final currentSection = definition.sections[sectionIndex];
    final currentQuestion = currentSection.questions[questionIndex];
    final option = currentQuestion.options[optionIndex].copyWith(label: label);
    final question = currentQuestion.replaceOption(optionIndex, option);
    return definition.replaceSection(
      sectionIndex,
      currentSection.replaceQuestion(questionIndex, question),
    );
  }, typed: 'option/$sectionIndex/$questionIndex/$optionIndex');

  void addOption(int sectionIndex, int questionIndex) => _mutate((definition) {
    final currentSection = definition.sections[sectionIndex];
    final currentQuestion = currentSection.questions[questionIndex];
    // Past any "Option 4" still there after another choice was removed.
    var ordinal = currentQuestion.options.length + 1;
    while (currentQuestion.options.any(
      (option) => option.label == 'Option $ordinal',
    )) {
      ordinal++;
    }
    final question = currentQuestion.addOption(
      HostFormQuestionOption.create(
        optionId: _newId('option'),
        ordinal: ordinal,
      ),
    );
    return definition.replaceSection(
      sectionIndex,
      currentSection.replaceQuestion(questionIndex, question),
    );
  });

  /// Takes a choice out of a question that has more than two. The draft
  /// changes; people keep the choices of the version they answered.
  void removeOption(int sectionIndex, int questionIndex, int optionIndex) =>
      _mutate((definition) {
        final currentSection = definition.sections[sectionIndex];
        final currentQuestion = currentSection.questions[questionIndex];
        if (!currentQuestion.canRemoveOption) return definition;
        final question = currentQuestion.removeOption(optionIndex);
        return definition.replaceSection(
          sectionIndex,
          currentSection.replaceQuestion(questionIndex, question),
        );
      });

  void addLogicRule({
    required String questionId,
    required HostFormLogicOperator operator,
    required List<Object?> expectedValues,
    required HostFormLogicAction action,
    String? targetQuestionId,
    String? targetSectionId,
  }) => _mutate(
    (definition) => definition.addLogicRule(
      HostFormLogicRule.create(
        ruleId: _newId('rule'),
        questionId: questionId,
        operator: operator,
        expectedValues: expectedValues,
        action: action,
        targetQuestionId: targetQuestionId,
        targetSectionId: targetSectionId,
      ),
    ),
  );

  void removeLogicRule(int index) =>
      _mutate((definition) => definition.removeLogicRule(index));

  Future<bool> validate() async {
    final actor = _editorAccountId;
    if (!editorBoundTo(actor)) return false;
    final serial = _reloadSerial;
    final current = state.asData?.value;
    if (current == null) return false;
    state = AsyncData(
      current.copyWith(operationInProgress: true, clearError: true),
    );
    try {
      final result = await ref
          .read(hostFormsRepositoryProvider)
          .validateDraft(
            organizerId: organizerId,
            formId: formId,
            definition: current.editor.definition,
          );
      if (!ref.mounted || serial != _reloadSerial || !editorBoundTo(actor)) {
        return false;
      }
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          editor: latest.editor.copyWith(validationIssues: result.issues),
          operationInProgress: false,
          clearError: true,
        ),
      );
      return result.valid;
    } on Object catch (error) {
      if (!ref.mounted || serial != _reloadSerial || !editorBoundTo(actor)) {
        return false;
      }
      state = AsyncData(
        current.copyWith(operationInProgress: false, error: error),
      );
      return false;
    }
  }

  Future<bool> publish() async {
    final actor = _editorAccountId;
    if (!editorBoundTo(actor)) return false;
    // What goes live has everything typed until the last save ended.
    do {
      if (!await saveNow()) return false;
      if (!ref.mounted || !editorBoundTo(actor)) return false;
    } while (state.asData?.value.saveState == HostFormSaveState.dirty);
    if (!await validate()) return false;
    if (!ref.mounted || !editorBoundTo(actor)) return false;
    final serial = _reloadSerial;
    final current = state.asData?.value;
    if (current == null) return false;
    state = AsyncData(
      current.copyWith(operationInProgress: true, clearError: true),
    );
    try {
      final summary = await ref
          .read(hostFormsRepositoryProvider)
          .publish(
            organizerId: organizerId,
            formId: formId,
            expectedRevision: current.editor.form.draftRevision,
          );
      if (!ref.mounted || serial != _reloadSerial || !editorBoundTo(actor)) {
        return false;
      }
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          editor: latest.editor.copyWith(form: summary),
          operationInProgress: false,
          clearError: true,
        ),
      );
      return true;
    } on Object catch (error) {
      if (!ref.mounted || serial != _reloadSerial || !editorBoundTo(actor)) {
        return false;
      }
      state = AsyncData(
        current.copyWith(operationInProgress: false, error: error),
      );
      return false;
    }
  }

  Future<bool> setLifecycle(HostFormLifecycleAction action) async {
    final actor = _editorAccountId;
    if (!editorBoundTo(actor)) return false;
    final serial = _reloadSerial;
    final current = state.asData?.value;
    if (current == null) return false;
    state = AsyncData(
      current.copyWith(operationInProgress: true, clearError: true),
    );
    try {
      final summary = await ref
          .read(hostFormsRepositoryProvider)
          .setLifecycle(
            organizerId: organizerId,
            formId: formId,
            expectedStatus: current.editor.form.status,
            action: action,
          );
      if (!ref.mounted || serial != _reloadSerial || !editorBoundTo(actor)) {
        return false;
      }
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          editor: latest.editor.copyWith(form: summary),
          operationInProgress: false,
          clearError: true,
        ),
      );
      return true;
    } on Object catch (error) {
      if (!ref.mounted || serial != _reloadSerial || !editorBoundTo(actor)) {
        return false;
      }
      state = AsyncData(
        current.copyWith(operationInProgress: false, error: error),
      );
      return false;
    }
  }

  @override
  void _forgetEdits() {
    _undoStack.clear();
    _redoStack.clear();
    _typed = null;
  }

  @override
  void _mutate(
    HostFormDefinition Function(HostFormDefinition definition) transform, {
    String? typed,
  }) {
    if (!editorBoundTo(_editorAccountId)) {
      unawaited(reload());
      return;
    }
    final current = state.asData?.value;
    if (current == null || current.operationInProgress) return;
    final definition = transform(current.editor.definition);
    if (identical(definition, current.editor.definition)) return;
    // Typing in one field is one step to undo, not one for each letter.
    if (typed == null || typed.isEmpty || typed != _typed) {
      _undoStack.add(current.editor.definition);
      if (_undoStack.length > 50) _undoStack.removeAt(0);
    }
    _typed = typed;
    _redoStack.clear();
    _replaceLocalDefinition(current, definition);
  }

  void undo() {
    if (!editorBoundTo(_editorAccountId)) {
      unawaited(reload());
      return;
    }
    final current = state.asData?.value;
    if (current == null || current.operationInProgress || _undoStack.isEmpty) {
      return;
    }
    _typed = null;
    final definition = _undoStack.removeLast();
    _redoStack.add(current.editor.definition);
    _replaceLocalDefinition(current, definition);
  }

  void redo() {
    if (!editorBoundTo(_editorAccountId)) {
      unawaited(reload());
      return;
    }
    final current = state.asData?.value;
    if (current == null || current.operationInProgress || _redoStack.isEmpty) {
      return;
    }
    _typed = null;
    final definition = _redoStack.removeLast();
    _undoStack.add(current.editor.definition);
    _replaceLocalDefinition(current, definition);
  }

  void _replaceLocalDefinition(
    HostFormEditorState current,
    HostFormDefinition definition,
  ) {
    _generation += 1;
    state = AsyncData(
      current.copyWith(
        editor: current.editor.copyWith(definition: definition),
        saveState: HostFormSaveState.dirty,
        canUndo: _undoStack.isNotEmpty,
        canRedo: _redoStack.isNotEmpty,
        clearError: true,
      ),
    );
    _scheduleSave();
  }

  String _newId(String prefix) {
    _idCounter += 1;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }
}

@riverpod
Future<HostFormShareAssets> hostFormShareAssetsController(
  Ref ref, {
  required String organizerId,
  required String formId,
}) => ref
    .read(hostFormsRepositoryProvider)
    .getShareAssets(organizerId: organizerId, formId: formId);

@riverpod
HostFormsController hostFormsController(Ref ref) =>
    HostFormsController(ref.watch(hostFormsRepositoryProvider));

class HostFormsController {
  const HostFormsController(this._repository);

  final HostFormsRepository _repository;

  Future<HostFormEditor> create({
    required String organizerId,
    required String templateId,
    required String requestId,
    String? title,
  }) => _repository.createForm(
    organizerId: organizerId,
    templateId: templateId,
    requestId: requestId,
    title: title,
  );

  /// A new draft with the same questions as [source].
  /// @internal Waiting for the owner: should hosts duplicate a form again?
  Future<HostFormEditor> duplicate({
    required HostFormSummary source,
    required String requestId,
  }) => _repository.duplicate(
    organizerId: source.organizerId,
    sourceFormId: source.formId,
    requestId: requestId,
  );

  /// Deletes a form that was never published ([HostFormSummary.canDeleteDraft]).
  /// @internal Waiting for the owner: should hosts delete draft forms again?
  Future<void> deleteDraft(HostFormSummary form) => _repository.deleteDraft(
    organizerId: form.organizerId,
    formId: form.formId,
    expectedRevision: form.draftRevision,
  );

  /// A share link of its own, so the answers it brings can be counted.
  /// @internal Waiting for the owner: should hosts make named share links again?
  Future<HostFormShareLink> createShareLink({
    required String organizerId,
    required String formId,
    required String label,
    required String? source,
    required String requestId,
  }) => _repository.createShareLink(
    organizerId: organizerId,
    formId: formId,
    label: label,
    source: source,
    requestId: requestId,
  );

  Future<HostFormConversionPreview> previewConversion({
    required String organizerId,
    required String responseId,
    required HostFormConversionKind kind,
    String? eventId,
  }) => _repository.previewConversion(
    organizerId: organizerId,
    responseId: responseId,
    kind: kind,
    eventId: eventId,
  );

  Future<HostFormConversionReceipt> convertResponse({
    required String organizerId,
    required String responseId,
    required HostFormConversionKind kind,
    required String requestId,
    String? eventId,
  }) => _repository.convertResponse(
    organizerId: organizerId,
    responseId: responseId,
    kind: kind,
    eventId: eventId,
    requestId: requestId,
  );
}
