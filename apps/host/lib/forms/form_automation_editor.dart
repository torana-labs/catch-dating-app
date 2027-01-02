import 'dart:async';

import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/forms/form_automation_action_section.dart';
import 'package:catch_host_app/forms/form_automation_labels.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A new or existing automation rule: its name, what starts it (a form
/// answer, a withdrawal, a matching answer, an accepted application or an
/// attended event), which form or event, a delay, the steps it runs and
/// whether it is on.
///
/// Reads the organizer's forms, tags, events and published questions, and
/// draft messages while a step hands off to one. Save checks the rule and
/// sends it through the existing revision-fenced automation command; it
/// runs nothing for anyone. Back returns to the list unless a save is on
/// its way.
class HostFormAutomationEditor extends ConsumerStatefulWidget {
  const HostFormAutomationEditor({
    super.key,
    required this.organizerId,
    required this.onSaved,
    required this.onCancel,
    this.scopeFormId,
    this.initialRule,
  });

  final String organizerId;

  /// The form the list is scoped to; the rule is bound to it.
  final String? scopeFormId;
  final HostFormAutomationRule? initialRule;
  final VoidCallback onSaved;
  final VoidCallback onCancel;

  @override
  ConsumerState<HostFormAutomationEditor> createState() =>
      _HostFormAutomationEditorState();
}

class _HostFormAutomationEditorState
    extends ConsumerState<HostFormAutomationEditor>
    with FormDraftKeeping {
  /// From right away to the seven days the server waits at most.
  static const _delays = [
    ...[0, 5, 10, 15, 30, 45, 60, 90, 120, 180, 360, 720],
    ...[1440, 2880, 10080],
  ];

  final _requestId = 'automation_${DateTime.now().microsecondsSinceEpoch}';
  late String _name = widget.initialRule?.name ?? '';
  late int _delay = widget.initialRule?.delayMinutes ?? 0;
  late String? _formId = widget.initialRule?.formId ?? widget.scopeFormId;
  late HostFormAutomationTrigger _trigger =
      widget.initialRule?.trigger ??
      (_formId == null
          ? HostFormAutomationTrigger.applicationAccepted
          : HostFormAutomationTrigger.responseSubmitted);
  late String? _eventId = widget.initialRule?.triggerEventId;
  late Map<String, Object?>? _condition = widget.initialRule?.condition
      ?.cast<String, Object?>();
  late bool _enabled = widget.initialRule?.enabled ?? false;
  late List<HostFormAutomationActionDraft> _actions;
  bool _saving = false;

  /// A save was tried while something was missing, so the fields say what.
  bool _tried = false;
  Object? _error;
  int _sequence = 0;
  late final Map<String, Object?> _saved;

  HostFormAutomationsController get _controller => ref.read(
    hostFormAutomationsControllerProvider(
      widget.organizerId,
      widget.scopeFormId,
    ).notifier,
  );

  @override
  void initState() {
    super.initState();
    _actions = [
      for (final action
          in widget.initialRule?.actions ?? const <HostFormAutomationAction>[])
        HostFormAutomationActionDraft.fromAction(action),
    ];
    if (_actions.isEmpty) _actions.add(_newAction());
    _saved = _values;
  }

  Map<String, Object?> get _values => {
    'name': _name,
    'delay': _delay,
    'enabled': _enabled,
    // One choice: a form, an event and an answer belong to their trigger.
    'when': {
      'trigger': _trigger.name,
      'formId': _formId,
      'eventId': _eventId,
      'condition': _condition,
    },
    'actions': [for (final action in _actions) action.toKept()],
  };

  @override
  Map<String, Object?>? get draftValues => draftChanges(_saved, _values);

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(() {
      if (values['name'] case final String text) _name = text;
      // An earlier version kept the delay as text.
      _delay = int.tryParse('${values['delay']}') ?? _delay;
      if (values['enabled'] case final bool on) _enabled = on;
      if (values['when'] case {'trigger': final String name} && final kept) {
        final trigger = HostFormAutomationTrigger.values.asNameMap()[name];
        if (trigger != null) {
          _trigger = trigger;
          _formId = kept['formId'] as String?;
          _eventId = kept['eventId'] as String?;
          _condition = (kept['condition'] as Map?)?.cast<String, Object?>();
        }
      }
      if (values['actions'] case final List<Object?> kept) {
        final actions = [
          for (final step in kept) ?HostFormAutomationActionDraft.kept(step),
        ];
        if (actions.isNotEmpty) _actions = actions;
      }
    });
    showCatchNotice(context, context.l10n.hostDraftBack);
  }

  void _edit(VoidCallback change) {
    setState(change);
    keepDraft();
  }

  HostFormAutomationActionDraft _newAction() =>
      HostFormAutomationActionDraft('action_${_requestId}_${_sequence++}');

  bool get _needsForm => switch (_trigger) {
    HostFormAutomationTrigger.responseSubmitted ||
    HostFormAutomationTrigger.responseWithdrawn ||
    HostFormAutomationTrigger.answerMatches => true,
    HostFormAutomationTrigger.applicationAccepted ||
    HostFormAutomationTrigger.eventAttended => false,
  };

  Object? get _expected =>
      (_condition?['expectedValues'] as List?)?.firstOrNull;

  /// The published question the answer condition is about.
  HostAudienceQuestionOption? _question(
    HostSavedAudienceFilterOptions source,
  ) => source.questions
      .where(
        (question) =>
            question.formId == _formId &&
            question.activeVersion &&
            question.questionId == _condition?['questionId'],
      )
      .firstOrNull;

  bool get _complete =>
      _name.trim().isNotEmpty &&
      (!_needsForm || _formId != null) &&
      (_trigger != HostFormAutomationTrigger.answerMatches ||
          _expected != null) &&
      _actions.every((action) => action.complete);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rule = widget.initialRule?.ruleId;
    watchDraft(
      'automation/${widget.organizerId}/'
      '${rule ?? 'new/${widget.scopeFormId ?? ''}'}',
    );
    // Keep the list's controller while the editor stands in for the list.
    ref.watch(
      hostFormAutomationsControllerProvider(
        widget.organizerId,
        widget.scopeFormId,
      ).notifier,
    );
    final optionsProvider = hostSavedAudienceFilterOptionsProvider(
      widget.organizerId,
    );
    final options = catchAsyncStateFromAsyncValue(ref.watch(optionsProvider));
    final messagesProvider = hostAutomationMessagesControllerProvider(
      widget.organizerId,
    );
    final messages =
        _actions.any(
          (action) =>
              action.kind == HostFormAutomationActionKind.campaignHandoff,
        )
        ? catchAsyncStateFromAsyncValue(ref.watch(messagesProvider))
        : null;
    final source = options.value;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) widget.onCancel();
      },
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-form-automation-editor'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: widget.initialRule == null
                ? l10n.hostAutomationNew
                : l10n.hostAutomationEdit,
            back: CatchTopBarBack(
              label: l10n.hostFormsBack,
              onPressed: _saving ? null : widget.onCancel,
            ),
          ),
          body: CatchFormScope(
            limits: hostFormAutomationLimits,
            // What is typed while the rule is being saved would be lost.
            child: AbsorbPointer(
              absorbing: _saving,
              child: CatchDataBody<HostSavedAudienceFilterOptions>(
                lane: CatchPageBodySize.reading,
                data: source != null
                    ? CatchData.ready(source)
                    : options.hasError
                    ? catchDataFailed(
                        context,
                        options.error!,
                        failed: l10n.hostAutomationSourcesLoadFailed,
                        errorContext: AppErrorContext.forms,
                        onRetry: () => ref.invalidate(optionsProvider),
                      )
                    : const CatchData.loading(),
                sample: const HostSavedAudienceFilterOptions.empty(),
                sectionsBuilder: (source) => [
                  CatchSection(
                    dividers: CatchSectionPlacement.none,
                    children: [
                      CatchTextField(
                        key: const ValueKey('automation-name'),
                        field: HostFormAutomationField.name,
                        label: l10n.hostAutomationName,
                        value: _name,
                        error: _tried && _name.trim().isEmpty
                            ? l10n.sharedValidationRequired
                            : null,
                        onChanged: (name) => _edit(() => _name = name),
                      ),
                      CatchChoiceField<HostFormAutomationTrigger>(
                        label: l10n.hostAutomationTrigger,
                        value: _trigger,
                        options: [
                          for (final trigger
                              in HostFormAutomationTrigger.values)
                            if (widget.scopeFormId == null ||
                                trigger !=
                                    HostFormAutomationTrigger.eventAttended)
                              CatchSelectionMenuItem(
                                value: trigger,
                                label: hostFormAutomationTriggerText(
                                  l10n,
                                  trigger,
                                ),
                              ),
                        ],
                        onChanged: (trigger) =>
                            _edit(() => _setTrigger(trigger!)),
                      ),
                      if (_trigger != HostFormAutomationTrigger.eventAttended)
                        CatchChoiceField<String>(
                          label: l10n.hostAutomationForm,
                          value: _formId ?? (_needsForm ? null : ''),
                          error: _needsForm && source.forms.isEmpty
                              ? l10n.hostAutomationNoForm
                              : _tried && _needsForm && _formId == null
                              ? l10n.sharedValidationRequired
                              : null,
                          options: [
                            // The empty one is any application form.
                            if (!_needsForm)
                              CatchSelectionMenuItem(
                                value: '',
                                label: l10n.hostAutomationAnyForm,
                              ),
                            for (final form in source.forms)
                              CatchSelectionMenuItem(
                                value: form.id,
                                label: form.title,
                              ),
                            if (_formId case final id?
                                when !source.forms.any((f) => f.id == id))
                              CatchSelectionMenuItem(
                                value: id,
                                label: l10n.hostAutomationConfigured,
                              ),
                          ],
                          onChanged: widget.scopeFormId != null
                              ? null
                              : (id) => _edit(() {
                                  _formId = id == '' ? null : id;
                                  _condition = null;
                                }),
                        )
                      else
                        CatchChoiceField<String>(
                          label: l10n.hostAutomationEvent,
                          value: _eventId ?? '',
                          options: [
                            CatchSelectionMenuItem(
                              value: '',
                              label: l10n.hostAutomationAnyEvent,
                            ),
                            for (final event in source.events)
                              CatchSelectionMenuItem(
                                value: event.id,
                                label: event.title,
                              ),
                            if (_eventId case final id?
                                when !source.events.any((e) => e.id == id))
                              CatchSelectionMenuItem(
                                value: id,
                                label: l10n.hostAutomationConfigured,
                              ),
                          ],
                          onChanged: (id) =>
                              _edit(() => _eventId = id == '' ? null : id),
                        ),
                      CatchChoiceField<int>(
                        key: const ValueKey('automation-delay'),
                        label: l10n.hostAutomationDelay,
                        help: l10n.hostAutomationDelayHelp,
                        value: _delay,
                        options: [
                          for (final minutes in {
                            ..._delays,
                            _delay,
                          }.toList()..sort())
                            CatchSelectionMenuItem(
                              value: minutes,
                              label: minutes == 0
                                  ? l10n.hostAutomationDelayNone
                                  : catchCopy(l10n).duration(minutes),
                            ),
                        ],
                        onChanged: (minutes) => _edit(() => _delay = minutes!),
                      ),
                      if (_trigger ==
                          HostFormAutomationTrigger.answerMatches) ...[
                        CatchChoiceField<HostAudienceQuestionOption>(
                          label: l10n.hostAutomationQuestion,
                          help: l10n.hostAutomationQuestionHelp,
                          value: _question(source),
                          error: _tried && _question(source) == null
                              ? l10n.sharedValidationRequired
                              : null,
                          options: [
                            for (final question in source.questions)
                              if (question.formId == _formId &&
                                  question.activeVersion)
                                CatchSelectionMenuItem(
                                  value: question,
                                  label: question.label,
                                ),
                          ],
                          onChanged: (question) => _edit(
                            () => _condition = {
                              'questionId': question!.questionId,
                              'operator': 'contains',
                              'expectedValues': <Object?>[],
                            },
                          ),
                        ),
                        CatchChoiceField<HostAudienceAnswerOption>(
                          label: l10n.hostAutomationAnswer,
                          value: _question(source)?.options
                              .where((answer) => answer.value == _expected)
                              .firstOrNull,
                          error: _tried && _expected == null
                              ? l10n.sharedValidationRequired
                              : null,
                          options: [
                            for (final answer
                                in _question(source)?.options ??
                                    const <HostAudienceAnswerOption>[])
                              CatchSelectionMenuItem(
                                value: answer,
                                label: answer.label,
                              ),
                          ],
                          onChanged: _question(source) == null
                              ? null
                              : (answer) => _edit(
                                  () => _condition = {
                                    ...?_condition,
                                    'expectedValues': [answer!.value],
                                  },
                                ),
                        ),
                      ],
                    ],
                  ),
                  for (final action in _actions) ...[
                    HostFormAutomationActionSection(
                      key: ValueKey(action.id),
                      action: action,
                      trigger: _trigger,
                      source: source,
                      messages:
                          messages?.value ??
                          (messages?.error == null
                              ? null
                              : HostAutomationMessagesState(
                                  messages: const [],
                                  error: messages!.error,
                                )),
                      showErrors: _tried,
                      onChanged: _edit,
                      onMessage: (id) => unawaited(_selectMessage(action, id)),
                      onMoreMessages: () => messages?.value == null
                          ? ref.invalidate(messagesProvider)
                          : ref.read(messagesProvider.notifier).loadMore(),
                    ),
                    if (_actions.length > 1)
                      CatchLinkRow(
                        title: l10n.hostAutomationRemoveAction,
                        destructive: true,
                        onTap: () => _edit(() => _actions.remove(action)),
                      ),
                  ],
                  if (_actions.length < 10)
                    CatchButton(
                      key: const ValueKey<String>('automation-add-action'),
                      label: l10n.hostAutomationAddAction,
                      variant: CatchButtonVariant.secondary,
                      leading: CatchIcon(CatchIcons.add),
                      fullWidth: true,
                      onPressed: () => _edit(() => _actions.add(_newAction())),
                    ),
                  CatchSettingRow(
                    title: l10n.hostAutomationEnabled,
                    support: l10n.hostAutomationEnableHelp,
                    value: _enabled,
                    onChanged: (on) => _edit(() => _enabled = on),
                  ),
                ],
              ),
            ),
          ),
          dock: CatchDock(
            header: _error != null
                ? CatchLocalizedErrorBanner(
                    _error!,
                    context: AppErrorContext.forms,
                  )
                : _tried && !_complete
                ? CatchNotice.inline(
                    key: const ValueKey<String>('automation-validation'),
                    body: l10n.hostAutomationRequired,
                    tone: CatchNoticeTone.danger,
                  )
                : null,
            primary: CatchDockAction(
              label: l10n.hostAutomationSave,
              loading: _saving,
              onPressed:
                  source == null ||
                      _actions.any((action) => action.loadingMessage)
                  ? null
                  : () => unawaited(_save()),
            ),
          ),
        ),
      ),
    );
  }

  /// A new trigger clears the answer condition and event, drops steps the
  /// trigger does not allow and keeps at least one step.
  void _setTrigger(HostFormAutomationTrigger value) {
    _trigger = value;
    _condition = null;
    _eventId = null;
    if (value == HostFormAutomationTrigger.eventAttended) _formId = null;
    final allowed = hostFormAutomationAllowedActions(value);
    _actions.removeWhere((action) => !allowed.contains(action.kind));
    if (_actions.isEmpty) _actions.add(_newAction());
  }

  Future<void> _selectMessage(
    HostFormAutomationActionDraft action,
    String id,
  ) async {
    bool current() =>
        mounted && _actions.contains(action) && action.campaignId == id;
    setState(() {
      action
        ..loadingMessage = true
        ..campaignId = id
        ..campaignRevision = null
        ..messageError = null;
    });
    try {
      final campaign = await _controller.inspectMessage(id);
      if (current()) _edit(() => action.campaignRevision = campaign.revision);
    } on Object catch (error) {
      if (current()) setState(() => action.messageError = error);
    } finally {
      if (current()) setState(() => action.loadingMessage = false);
    }
  }

  Future<void> _save() async {
    if (!_complete) {
      setState(() {
        _tried = true;
        _error = null;
      });
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final drop = dropDraft;
    try {
      await _controller.saveRule(
        requestId: _requestId,
        name: _name.trim(),
        enabled: _enabled,
        trigger: _trigger,
        selectedFormId: _formId,
        triggerEventId: _eventId,
        delayMinutes: _delay,
        condition: _condition,
        actions: [for (final action in _actions) action.toJson()],
        existing: widget.initialRule,
      );
      await drop();
      if (mounted) widget.onSaved();
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
