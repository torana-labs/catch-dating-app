part of 'organizer_moments_screen.dart';

/// Creates or revises a moment through upsertOrganizerMoment. Revising an
/// armed moment drops it back to draft with approval cleared — the backend
/// owns that lifecycle; the form only submits the new definition.
class OrganizerMomentEditScreen extends ConsumerStatefulWidget {
  const OrganizerMomentEditScreen({
    super.key,
    required this.scope,
    this.initialMoment,
    required this.onSaved,
    required this.onCancel,
  });

  final OrganizerMomentScope scope;
  final OrganizerMoment? initialMoment;
  final VoidCallback onSaved;
  final VoidCallback onCancel;

  @override
  ConsumerState<OrganizerMomentEditScreen> createState() =>
      _OrganizerMomentEditScreenState();
}

/// The texts of a message whose length the server limits.
enum _MomentField { name, title }

final _momentLimits = <Object, CatchFieldLimits>{
  _MomentField.name:
      CatchContractConstraints.upsertOrganizerMomentCallablePayloadName.limits,
  _MomentField.title: CatchContractConstraints
      .upsertOrganizerMomentCallablePayloadActionTitleTemplate
      .limits,
};

class _OrganizerMomentEditScreenState
    extends ConsumerState<OrganizerMomentEditScreen>
    with FormDraftKeeping {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late int _offsetMinutes;

  /// What the message names, by the server's ids; null until picked.
  String? _anchorFunctionId;
  String? _triggerFunctionId;
  String? _audienceFunctionId;
  String? _connectionId;
  String? _templateId;
  String? _notificationType;

  /// Staff at any of these places; empty is everyone with the duty.
  Set<String> _audienceScopeIds = const {};

  late final _duties = MomentStaffDuties(widget.scope.kind);

  /// The duty a staff message goes to, by its stored name; null until picked.
  String? _audienceDuty;
  late final TextEditingController _variables;

  /// The duty its attention item is for; null until picked.
  String? _actionDuty;
  late final TextEditingController _titleTemplate;

  late OrganizerMomentInitiationKind _initiationKind;
  DateTime? _scheduledAt;
  late OrganizerMomentAnchorKind _anchorKind;
  late OrganizerMomentTriggerKind _triggerKind;
  late OrganizerMomentSense _sense;
  late OrganizerMomentAudienceKind _audienceKind;
  late bool _participantsSignedUp;
  late Set<OrganizerMomentRsvpState> _audienceRsvp;
  late bool _householdDedupe;
  late bool _travelTimeLead;
  late bool _rsvpPendingOnly;
  late OrganizerMomentActionKind _actionKind;
  late OrganizerMomentAttentionSeverity _severity;

  bool _busy = false;
  Object? _error;
  String? _validation;

  @override
  void initState() {
    super.initState();
    final moment = widget.initialMoment;
    _name = TextEditingController(text: moment?.name ?? '');
    _initiationKind =
        moment?.initiation.kind ?? OrganizerMomentInitiationKind.manual;
    _scheduledAt = moment?.initiation.atMillis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(moment!.initiation.atMillis!);
    _anchorKind =
        moment?.initiation.anchorKind ?? OrganizerMomentAnchorKind.scopeStart;
    final anchorId = moment?.initiation.anchorId;
    _anchorFunctionId = _functionAnchored ? anchorId : null;
    _offsetMinutes = moment?.initiation.offsetMinutes ?? 0;
    _triggerKind =
        moment?.initiation.triggerKind ??
        OrganizerMomentTriggerKind.flightDisrupted;
    _triggerFunctionId = moment?.initiation.functionId;
    _sense = moment?.sense ?? OrganizerMomentSense.audience;
    _audienceKind =
        moment?.audience.kind ?? OrganizerMomentAudienceKind.eventParticipants;
    _participantsSignedUp =
        moment?.audience.statuses.contains('signedUp') ?? true;
    _audienceFunctionId = moment?.audience.functionId;
    _audienceRsvp =
        (moment?.audience.rsvp ?? const [OrganizerMomentRsvpState.attending])
            .toSet();
    _householdDedupe = moment?.audience.householdDedupe ?? true;
    _travelTimeLead = moment?.audience.travelTimeLead ?? false;
    _rsvpPendingOnly = moment?.audience.rsvpPendingOnly ?? false;
    _audienceDuty = _duties.known(moment?.audience.duty);
    _audienceScopeIds = {...?moment?.audience.scopeIds};
    _actionKind = moment?.action.kind ?? OrganizerMomentActionKind.push;
    _connectionId = moment?.action.connectionId;
    _templateId = ProgramMessageTemplate.fromKey(
      moment?.action.templateId,
    )?.key;
    _variables = TextEditingController(
      text: momentVariablesText(moment?.action.variables ?? const {}),
    );
    _notificationType = moment?.action.notificationType;
    _actionDuty = _duties.known(moment?.action.duty);
    _severity =
        moment?.action.severity ?? OrganizerMomentAttentionSeverity.info;
    _titleTemplate = TextEditingController(
      text: moment?.action.titleTemplate ?? '',
    );
    _saved = _values;
    for (final controller in _texts.values) {
      controller.addListener(keepDraft);
    }
  }

  /// Every text of the message, by the name its draft has.
  late final _texts = {
    'name': _name,
    'variables': _variables,
    'titleTemplate': _titleTemplate,
  };
  late final Map<String, Object?> _saved;

  @override
  Map<String, Object?>? get draftValues => draftChanges(_saved, _values);

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(() => _putBack(values));
    showCatchNotice(context, context.l10n.hostDraftBack);
  }

  void _edit(VoidCallback change) {
    setState(change);
    keepDraft();
  }

  @override
  void dispose() {
    for (final controller in [_name, _variables, _titleTemplate]) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _functionAnchored =>
      _anchorKind == OrganizerMomentAnchorKind.functionStart ||
      _anchorKind == OrganizerMomentAnchorKind.functionEnd;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final programId = widget.scope.programId;
    final program = programId == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(organizerProgramDetailProvider(programId)),
          );
    final organizerId = program?.value?.program.organizerId;
    final setup =
        organizerId == null ||
            _actionKind != OrganizerMomentActionKind.sendTemplate
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(hostMessagingSetupProvider(organizerId)),
          );
    final choices = MomentChoices(
      l,
      program: program?.value,
      setup: setup?.value,
    );
    final places = choices.places(_audienceScopeIds);
    final listsError = program?.value == null ? program?.error : null;
    final setupError = setup?.value == null ? setup?.error : null;
    watchDraft(
      'automatic-message/${widget.scope.scopeId}/'
      '${widget.initialMoment?.momentId ?? 'new'}',
    );
    return PopScope(
      canPop: !_busy,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-moment-edit-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: widget.initialMoment == null
                ? l.hostMomentsNew
                : l.hostMomentEdit,
            back: CatchTopBarBack(
              onPressed: () {
                if (!_busy) widget.onCancel();
              },
            ),
          ),
          dock: CatchDock(
            header: switch ((_error, _validation)) {
              (final error?, _) => CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.event,
              ),
              (_, final message?) => CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                body: message,
              ),
              _ => null,
            },
            primary: CatchDockAction(
              label: l.hostMomentSave,
              key: const ValueKey('moment-save'),
              loading: _busy,
              onPressed: _save,
            ),
          ),
          body: CatchPageBody.sections([
            // What is typed while it saves would be lost with the page.
            AbsorbPointer(
              absorbing: _busy,
              child: Form(
                key: _formKey,
                child: CatchFormScope(
                  limits: _momentLimits,
                  child: CatchSectionList(
                    emptyStateOmitted: true,
                    children: [
                      if (listsError ?? setupError case final error?)
                        CatchLocalizedErrorBanner(
                          error,
                          context: AppErrorContext.event,
                          onRetry: () => ref.invalidate(
                            listsError == null
                                ? hostMessagingSetupProvider(organizerId!)
                                : organizerProgramDetailProvider(programId!),
                          ),
                        ),
                      CatchSection(
                        dividers: CatchSectionPlacement.none,
                        children: [
                          CatchTextField(
                            key: const ValueKey('moment-name'),
                            field: _MomentField.name,
                            label: l.hostMomentName,
                            value: _name.text,
                            onChanged: (text) =>
                                setState(() => _name.text = text),
                          ),
                        ],
                      ),
                      CatchSection(
                        title: l.hostMomentWhen,
                        dividers: CatchSectionPlacement.none,
                        children: [
                          CatchChoiceField<OrganizerMomentInitiationKind>(
                            key: const ValueKey('moment-initiation'),
                            label: l.hostMomentInitiation,
                            value: _initiationKind,
                            options: [
                              for (final kind
                                  in OrganizerMomentInitiationKind.values)
                                CatchSelectionMenuItem(
                                  value: kind,
                                  label: _initiationLabel(l, kind),
                                ),
                            ],
                            onChanged: (picked) =>
                                _edit(() => _initiationKind = picked!),
                          ),
                          if (_initiationKind ==
                              OrganizerMomentInitiationKind.scheduled)
                            CatchPickerField(
                              key: const ValueKey('moment-schedule'),
                              label: l.hostMomentFireTime,
                              text: switch (_scheduledAt) {
                                null => null,
                                final at => AppTimeFormatters.dateTime(at),
                              },
                              placeholder: l.hostMomentFireTimeEmpty,
                              icon: CatchIcons.date,
                              onOpen: _pickSchedule,
                            ),
                          if (_initiationKind ==
                              OrganizerMomentInitiationKind.anchored) ...[
                            CatchChoiceField<OrganizerMomentAnchorKind>(
                              key: const ValueKey('moment-anchor'),
                              label: l.hostMomentAnchor,
                              value: _anchorKind,
                              options: [
                                for (final anchor in momentAnchors(
                                  widget.scope,
                                  {
                                    _anchorKind,
                                    widget.initialMoment?.initiation.anchorKind,
                                  },
                                ))
                                  CatchSelectionMenuItem(
                                    value: anchor,
                                    label: _anchorLabel(
                                      l,
                                      anchor,
                                      widget.scope.kind,
                                    ),
                                  ),
                              ],
                              onChanged: (picked) =>
                                  _edit(() => _anchorKind = picked!),
                            ),
                            CatchChoiceField<int>(
                              key: const ValueKey('moment-offset'),
                              label: l.hostMomentOffset,
                              value: _offsetMinutes,
                              options: [
                                for (final minutes in {
                                  ..._leads,
                                  _offsetMinutes,
                                }.toList()..sort())
                                  CatchSelectionMenuItem(
                                    value: minutes,
                                    label:
                                        _offsetSummary(context, minutes) ??
                                        l.hostMomentOffsetNow,
                                  ),
                              ],
                              onChanged: (minutes) =>
                                  _edit(() => _offsetMinutes = minutes!),
                            ),
                            if (_functionAnchored)
                              CatchChoiceField<String>(
                                key: const ValueKey('moment-anchor-function'),
                                label: l.hostMomentFunction,
                                value: _anchorFunctionId,
                                options: choices.functions(_anchorFunctionId),
                                onChanged: (id) =>
                                    _edit(() => _anchorFunctionId = id),
                              ),
                          ],
                          if (_initiationKind ==
                              OrganizerMomentInitiationKind.triggered) ...[
                            CatchChoiceField<OrganizerMomentTriggerKind>(
                              key: const ValueKey('moment-trigger'),
                              label: l.hostMomentTrigger,
                              value: _triggerKind,
                              options: [
                                for (final trigger
                                    in OrganizerMomentTriggerKind.values)
                                  CatchSelectionMenuItem(
                                    value: trigger,
                                    label: _triggerLabel(l, trigger),
                                  ),
                              ],
                              onChanged: (picked) =>
                                  _edit(() => _triggerKind = picked!),
                            ),
                            if (widget.scope.programId != null)
                              CatchChoiceField<String>(
                                key: const ValueKey('moment-trigger-function'),
                                label: l.hostMomentFunction,
                                value: _triggerFunctionId,
                                options: choices.functions(_triggerFunctionId),
                                optional: true,
                                onChanged: (id) =>
                                    _edit(() => _triggerFunctionId = id),
                              ),
                          ],
                        ],
                      ),
                      CatchSection(
                        title: l.hostMomentAudienceSection,
                        dividers: CatchSectionPlacement.none,
                        children: [
                          CatchChoiceField<OrganizerMomentSense>(
                            label: l.hostMomentSense,
                            value: _sense,
                            options: [
                              for (final sense in OrganizerMomentSense.values)
                                CatchSelectionMenuItem(
                                  value: sense,
                                  label: switch (sense) {
                                    OrganizerMomentSense.individual =>
                                      l.hostMomentSenseIndividual,
                                    OrganizerMomentSense.audience =>
                                      l.hostMomentSenseAudience,
                                  },
                                ),
                            ],
                            onChanged: (picked) =>
                                _edit(() => _sense = picked!),
                          ),
                          CatchChoiceField<OrganizerMomentAudienceKind>(
                            label: l.hostMomentAudience,
                            value: _audienceKind,
                            options: [
                              for (final kind in momentAudiences(widget.scope, {
                                _audienceKind,
                              }))
                                CatchSelectionMenuItem(
                                  value: kind,
                                  label: _audienceLabel(l, kind),
                                ),
                            ],
                            onChanged: (picked) =>
                                _edit(() => _audienceKind = picked!),
                          ),
                          if (_audienceKind ==
                              OrganizerMomentAudienceKind.functionGuests) ...[
                            CatchChoiceField<String>(
                              key: const ValueKey('moment-audience-function'),
                              label: l.hostMomentFunction,
                              value: _audienceFunctionId,
                              options: choices.functions(_audienceFunctionId),
                              onChanged: (id) =>
                                  _edit(() => _audienceFunctionId = id),
                            ),
                            CatchControlField(
                              key: const ValueKey('moment-audience-rsvp'),
                              label: l.hostMomentRsvp,
                              child: CatchChoiceInput<OrganizerMomentRsvpState>(
                                values: OrganizerMomentRsvpState.values,
                                itemLabelBuilder: (state) => switch (state) {
                                  OrganizerMomentRsvpState.attending =>
                                    l.hostMomentRsvpAttending,
                                  OrganizerMomentRsvpState.maybe =>
                                    l.hostMomentRsvpMaybe,
                                },
                                selected: _audienceRsvp,
                                mode: CatchChipMode.multiple,
                                allowEmptySelection: true,
                                onChanged: (states) =>
                                    _edit(() => _audienceRsvp = states),
                              ),
                            ),
                          ],
                          if (_audienceKind ==
                              OrganizerMomentAudienceKind.staffDuty) ...[
                            CatchChoiceField<String>(
                              key: const ValueKey('moment-audience-duty'),
                              label: l.hostMomentDuty,
                              value: _audienceDuty,
                              options: [
                                for (final duty in _duties.names)
                                  CatchSelectionMenuItem(
                                    value: duty,
                                    label: _duties.label(l, duty),
                                  ),
                              ],
                              onChanged: (picked) =>
                                  _edit(() => _audienceDuty = picked!),
                            ),
                            // Event staff hold a role for the whole event, so
                            // places narrow only a program's duties.
                            if (_duties.forProgram && places.isNotEmpty)
                              CatchControlField(
                                key: const ValueKey('moment-audience-scopes'),
                                label: l.hostMomentPlaces,
                                help: _audienceScopeIds.isEmpty
                                    ? l.hostMomentPlacesAll
                                    : null,
                                child: CatchChoiceInput<String>(
                                  values: [
                                    for (final place in places) place.value,
                                  ],
                                  itemLabelBuilder: (id) => places
                                      .firstWhere((place) => place.value == id)
                                      .label,
                                  selected: _audienceScopeIds,
                                  mode: CatchChipMode.multiple,
                                  allowEmptySelection: true,
                                  onChanged: (ids) =>
                                      _edit(() => _audienceScopeIds = ids),
                                ),
                              ),
                          ],
                        ],
                      ),
                      // Switches read as rows, so they stand apart from the fields.
                      if (_audienceKind !=
                              OrganizerMomentAudienceKind.staffDuty &&
                          _audienceKind != OrganizerMomentAudienceKind.subject)
                        CatchSection(
                          children: [
                            if (_audienceKind ==
                                OrganizerMomentAudienceKind.eventParticipants)
                              CatchSettingRow(
                                title: l.hostMomentSignedUpOnly,
                                contractExemption:
                                    'Toggle derives the eventParticipants statuses array; signedUp is the only supported status today.',
                                value: _participantsSignedUp,
                                onChanged: (on) =>
                                    _edit(() => _participantsSignedUp = on),
                              ),
                            if (_audienceKind ==
                                OrganizerMomentAudienceKind.functionGuests) ...[
                              CatchSettingRow(
                                title: l.hostMomentHouseholdDedupe,
                                contract: CatchContractConstraints
                                    .upsertOrganizerMomentCallablePayloadAudienceHouseholdDedupe,
                                value: _householdDedupe,
                                onChanged: (on) =>
                                    _edit(() => _householdDedupe = on),
                              ),
                              CatchSettingRow(
                                key: const ValueKey(
                                  'moment-audience-travel-lead',
                                ),
                                title: l.hostMomentTravelTimeLead,
                                contract: CatchContractConstraints
                                    .upsertOrganizerMomentCallablePayloadAudienceTravelTimeLead,
                                value: _travelTimeLead,
                                onChanged: (on) =>
                                    _edit(() => _travelTimeLead = on),
                              ),
                            ],
                            if (_audienceKind ==
                                OrganizerMomentAudienceKind.households)
                              CatchSettingRow(
                                title: l.hostMomentRsvpPendingOnly,
                                contract: CatchContractConstraints
                                    .upsertOrganizerMomentCallablePayloadAudienceRsvpPendingOnly,
                                value: _rsvpPendingOnly,
                                onChanged: (on) =>
                                    _edit(() => _rsvpPendingOnly = on),
                              ),
                          ],
                        ),
                      CatchSection(
                        title: l.hostMomentActionSection,
                        dividers: CatchSectionPlacement.none,
                        children: [
                          CatchChoiceField<OrganizerMomentActionKind>(
                            label: l.hostMomentAction,
                            value: _actionKind,
                            options: [
                              for (final kind in momentActions(widget.scope, {
                                _actionKind,
                              }))
                                CatchSelectionMenuItem(
                                  value: kind,
                                  label: _actionLabel(l, kind),
                                ),
                            ],
                            onChanged: (picked) =>
                                _edit(() => _actionKind = picked!),
                          ),
                          if (_actionKind ==
                              OrganizerMomentActionKind.sendTemplate) ...[
                            CatchChoiceField<String>(
                              key: const ValueKey('moment-connection'),
                              label: l.hostMomentNumber,
                              value: _connectionId,
                              options: choices.numbers(_connectionId),
                              help:
                                  choices.setup != null &&
                                      choices.setup?.connection == null
                                  ? l.hostProgramMessageNoSender
                                  : null,
                              onChanged: (id) =>
                                  _edit(() => _connectionId = id),
                            ),
                            CatchChoiceField<String>(
                              key: const ValueKey('moment-template'),
                              label: l.hostMomentTemplate,
                              value: _templateId,
                              options: choices.templates,
                              onChanged: (id) => _edit(() => _templateId = id),
                            ),
                            CatchTextField.paragraph(
                              // No contract: one key=value pair per line, checked when it is saved.
                              key: const ValueKey('moment-variables'),
                              label: l.hostMomentVariables,
                              lines: 2,
                              value: _variables.text,
                              onChanged: (text) =>
                                  setState(() => _variables.text = text),
                            ),
                          ],
                          if (_actionKind ==
                              OrganizerMomentActionKind.push) ...[
                            CatchChoiceField<String>(
                              key: const ValueKey('moment-notification-type'),
                              label: l.hostMomentNotificationType,
                              value: _notificationType,
                              options: choices.notifications(
                                widget.scope,
                                widget.initialMoment?.action.notificationType,
                              ),
                              help: switch (MomentNotification.fromName(
                                _notificationType,
                              )) {
                                null => null,
                                final kind => l.hostMomentNotificationSetting(
                                  setting: kind.settingLabel(l),
                                ),
                              },
                              onChanged: (kind) =>
                                  _edit(() => _notificationType = kind),
                            ),
                          ],
                          if (_actionKind ==
                              OrganizerMomentActionKind.staffAttention) ...[
                            CatchChoiceField<String>(
                              key: const ValueKey('moment-action-duty'),
                              label: l.hostMomentDuty,
                              value: _actionDuty,
                              options: [
                                for (final duty in _duties.names)
                                  CatchSelectionMenuItem(
                                    value: duty,
                                    label: _duties.label(l, duty),
                                  ),
                              ],
                              onChanged: (picked) =>
                                  _edit(() => _actionDuty = picked!),
                            ),
                            CatchChoiceField<OrganizerMomentAttentionSeverity>(
                              label: l.hostMomentSeverity,
                              value: _severity,
                              options: [
                                for (final severity
                                    in OrganizerMomentAttentionSeverity.values)
                                  CatchSelectionMenuItem(
                                    value: severity,
                                    label: switch (severity) {
                                      OrganizerMomentAttentionSeverity.info =>
                                        l.hostMomentSeverityInfo,
                                      OrganizerMomentAttentionSeverity
                                          .warning =>
                                        l.hostMomentSeverityWarning,
                                      OrganizerMomentAttentionSeverity.urgent =>
                                        l.hostMomentSeverityUrgent,
                                    },
                                  ),
                              ],
                              onChanged: (picked) =>
                                  _edit(() => _severity = picked!),
                            ),
                            CatchTextField(
                              key: const ValueKey('moment-title-template'),
                              field: _MomentField.title,
                              label: l.hostMomentTitleTemplate,
                              value: _titleTemplate.text,
                              onChanged: (text) =>
                                  setState(() => _titleTemplate.text = text),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ], lane: CatchPageBodySize.reading),
        ),
      ),
    );
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final date = await showCatchDatePicker(
      copy: catchDatePickerCopy(context.l10n),
      context: context,
      initialDate: _scheduledAt ?? now.add(const Duration(hours: 1)),
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (!mounted || date == null) return;
    final time = await showCatchTimePicker(
      copy: catchTimePickerCopy(context.l10n),
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt ?? now),
    );
    if (!mounted || time == null) return;
    _edit(
      () => _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  String? _validate() {
    final l = context.l10n;
    if (_name.text.trim().isEmpty) return l.hostMomentNameRequired;
    if (_initiationKind == OrganizerMomentInitiationKind.scheduled &&
        _scheduledAt == null) {
      return l.hostMomentFireTimeRequired;
    }
    if (_initiationKind == OrganizerMomentInitiationKind.anchored &&
        _functionAnchored &&
        _anchorFunctionId == null) {
      return l.hostMomentFunctionRequired;
    }
    if (_audienceKind == OrganizerMomentAudienceKind.functionGuests &&
        _audienceFunctionId == null) {
      return l.hostMomentFunctionRequired;
    }
    if (_audienceKind == OrganizerMomentAudienceKind.staffDuty &&
        _audienceDuty == null) {
      return l.hostMomentDutyRequired;
    }
    if (_actionKind == OrganizerMomentActionKind.staffAttention &&
        _actionDuty == null) {
      return l.hostMomentDutyRequired;
    }
    if (_actionKind == OrganizerMomentActionKind.sendTemplate &&
        (_connectionId == null || _templateId == null)) {
      return l.hostMomentTemplateRequired;
    }
    if (_actionKind == OrganizerMomentActionKind.push &&
        _notificationType == null) {
      return l.hostMomentNotificationRequired;
    }
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final invalid = _validate();
    if (invalid != null) {
      setState(() {
        _error = null;
        _validation = invalid;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _validation = null;
    });
    final drop = dropDraft;
    try {
      // provider-graph: ownership-widget-async:_OrganizerMomentEditScreenState._save:await:organizerMomentsControllerProvider.save watch CAT156 -- Existing bounded review signal at _OrganizerMomentEditScreenState._save (await:organizerMomentsControllerProvider.save). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await ref
          .read(organizerMomentsControllerProvider(widget.scope).notifier)
          .save(
            momentId: widget.initialMoment?.momentId,
            name: _name.text.trim(),
            initiation: _buildInitiation(),
            sense: _sense,
            audience: _buildAudience(),
            action: _buildAction(),
          );
      await drop();
      if (mounted) widget.onSaved();
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
