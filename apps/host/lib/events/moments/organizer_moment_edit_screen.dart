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

class _OrganizerMomentEditScreenState
    extends ConsumerState<OrganizerMomentEditScreen>
    with FormDraftKeeping {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _legId;
  late final TextEditingController _offset;

  /// What the message names, by the server's ids; null until picked.
  String? _anchorFunctionId;
  String? _triggerFunctionId;
  String? _audienceFunctionId;
  String? _connectionId;
  String? _templateId;

  /// Staff at any of these places; empty is everyone with the duty.
  Set<String> _audienceScopeIds = const {};

  late final _duties = MomentStaffDuties(widget.scope.kind);

  /// The duty a staff message goes to, by its stored name; null until picked.
  String? _audienceDuty;
  late final TextEditingController _variables;
  late final TextEditingController _notificationType;
  late final TextEditingController _preferenceKey;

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
  VoidCallback? _retryError;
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
    _legId = TextEditingController(
      text: _anchorKind == OrganizerMomentAnchorKind.travelLegTime
          ? anchorId
          : null,
    );
    _offset = TextEditingController(
      text: '${moment?.initiation.offsetMinutes ?? 0}',
    );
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
    _notificationType = TextEditingController(
      text: moment?.action.notificationType ?? '',
    );
    _preferenceKey = TextEditingController(
      text: moment?.action.preferenceKey ?? '',
    );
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
    'legId': _legId,
    'offset': _offset,
    'variables': _variables,
    'notificationType': _notificationType,
    'preferenceKey': _preferenceKey,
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
    for (final controller in [
      _name,
      _legId,
      _offset,
      _variables,
      _notificationType,
      _preferenceKey,
      _titleTemplate,
    ]) {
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
            back: CatchTopBarBack(onPressed: _busy ? () {} : widget.onCancel),
          ),
          dock: CatchDock(
            primary: CatchDockAction(
              label: l.hostMomentSave,
              key: const ValueKey('moment-save'),
              loading: _busy,
              onPressed: _busy ? null : _save,
            ),
          ),
          body: CatchPageBody.screen(
            lane: CatchPageBodySize.reading,
            child: Form(
              key: _formKey,
              child: CatchStack(
                gap: CatchStackGap.section,
                children: [
                  if (_error case final error?)
                    CatchLocalizedErrorState(
                      error,
                      context: AppErrorContext.event,
                      mode: CatchErrorStateMode.compact,
                      onRetry: _busy ? null : (_retryError ?? _save),
                    ),
                  if (listsError ?? setupError case final error?)
                    CatchLocalizedErrorState(
                      error,
                      context: AppErrorContext.event,
                      mode: CatchErrorStateMode.compact,
                      onRetry: () => ref.invalidate(
                        listsError == null
                            ? hostMessagingSetupProvider(organizerId!)
                            : organizerProgramDetailProvider(programId!),
                      ),
                    ),
                  if (_validation case final message?)
                    CatchText(
                      message,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.danger,
                    ),
                  CatchSection(
                    children: [
                      CatchField.input(
                        copy: catchFieldCopy(l),
                        key: const ValueKey('moment-name'),
                        title: l.hostMomentName,
                        contract: CatchContractConstraints
                            .upsertOrganizerMomentCallablePayloadName,
                        controller: _name,
                        states: <WidgetState>{if (_busy) WidgetState.disabled},
                      ),
                    ],
                  ),
                  CatchSection(
                    title: l.hostMomentWhen,
                    children: [
                      CatchField<OrganizerMomentInitiationKind>.select(
                        copy: catchFieldCopy(l),
                        title: l.hostMomentInitiation,
                        contract: CatchContractConstraints
                            .upsertOrganizerMomentCallablePayloadInitiationKind,
                        contractValueBuilder: (kind) => kind.name,
                        values: OrganizerMomentInitiationKind.values,
                        itemLabelBuilder: (kind) => _initiationLabel(l, kind),
                        value: _initiationKind,
                        states: <WidgetState>{if (_busy) WidgetState.disabled},
                        onChanged: (kind) {
                          if (kind != null) {
                            _edit(() => _initiationKind = kind);
                          }
                        },
                      ),
                      if (_initiationKind ==
                          OrganizerMomentInitiationKind.scheduled)
                        CatchField.nav(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentFireTime,
                          body: _scheduledAt == null
                              ? l.hostMomentFireTimeEmpty
                              : AppTimeFormatters.dateTime(_scheduledAt!),
                          icon: CatchIcons.date,
                          onTap: _busy ? null : _pickSchedule,
                        ),
                      if (_initiationKind ==
                          OrganizerMomentInitiationKind.anchored) ...[
                        CatchField<OrganizerMomentAnchorKind>.select(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentAnchor,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadInitiationAnchorKind,
                          contractValueBuilder: (anchor) => anchor.name,
                          values: momentAnchors(widget.scope, _anchorKind),
                          itemLabelBuilder: (anchor) => _anchorLabel(l, anchor),
                          value: _anchorKind,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                          onChanged: (anchor) {
                            if (anchor != null) {
                              _edit(() => _anchorKind = anchor);
                            }
                          },
                        ),
                        CatchField.input(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-offset'),
                          title: l.hostMomentOffset,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadInitiationOffsetMinutes,
                          controller: _offset,
                          keyboardType: TextInputType.number,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                        ),
                        if (_functionAnchored)
                          CatchChoiceField<String>(
                            key: const ValueKey('moment-anchor-function'),
                            label: l.hostMomentFunction,
                            value: _anchorFunctionId,
                            options: choices.functions(_anchorFunctionId),
                            onChanged: _busy
                                ? null
                                : (id) => _edit(() => _anchorFunctionId = id),
                          ),
                        if (_anchorKind ==
                            OrganizerMomentAnchorKind.travelLegTime)
                          CatchField.input(
                            copy: catchFieldCopy(l),
                            key: const ValueKey('moment-anchor-id'),
                            title: l.hostMomentAnchorId,
                            contract: CatchContractConstraints
                                .upsertOrganizerMomentCallablePayloadInitiationAnchorId,
                            controller: _legId,
                            states: <WidgetState>{
                              if (_busy) WidgetState.disabled,
                            },
                          ),
                      ],
                      if (_initiationKind ==
                          OrganizerMomentInitiationKind.triggered) ...[
                        CatchField<OrganizerMomentTriggerKind>.select(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentTrigger,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadInitiationTriggerKind,
                          contractValueBuilder: (trigger) => trigger.name,
                          values: OrganizerMomentTriggerKind.values,
                          itemLabelBuilder: (trigger) =>
                              _triggerLabel(l, trigger),
                          value: _triggerKind,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                          onChanged: (trigger) {
                            if (trigger != null) {
                              _edit(() => _triggerKind = trigger);
                            }
                          },
                        ),
                        if (widget.scope.programId != null)
                          CatchChoiceField<String>(
                            key: const ValueKey('moment-trigger-function'),
                            label: l.hostMomentFunction,
                            value: _triggerFunctionId,
                            options: choices.functions(_triggerFunctionId),
                            optional: true,
                            onChanged: _busy
                                ? null
                                : (id) => _edit(() => _triggerFunctionId = id),
                          ),
                      ],
                    ],
                  ),
                  CatchSection(
                    title: l.hostMomentAudienceSection,
                    children: [
                      CatchField<OrganizerMomentSense>.select(
                        copy: catchFieldCopy(l),
                        title: l.hostMomentSense,
                        contract: CatchContractConstraints
                            .upsertOrganizerMomentCallablePayloadSense,
                        contractValueBuilder: (sense) => sense.name,
                        values: OrganizerMomentSense.values,
                        itemLabelBuilder: (sense) => switch (sense) {
                          OrganizerMomentSense.individual =>
                            l.hostMomentSenseIndividual,
                          OrganizerMomentSense.audience =>
                            l.hostMomentSenseAudience,
                        },
                        value: _sense,
                        states: <WidgetState>{if (_busy) WidgetState.disabled},
                        onChanged: (sense) {
                          if (sense != null) _edit(() => _sense = sense);
                        },
                      ),
                      CatchField<OrganizerMomentAudienceKind>.select(
                        copy: catchFieldCopy(l),
                        title: l.hostMomentAudience,
                        contract: CatchContractConstraints
                            .upsertOrganizerMomentCallablePayloadAudienceKind,
                        contractValueBuilder: (kind) => kind.name,
                        values: momentAudiences(widget.scope, _audienceKind),
                        itemLabelBuilder: (kind) => _audienceLabel(l, kind),
                        value: _audienceKind,
                        states: <WidgetState>{if (_busy) WidgetState.disabled},
                        onChanged: (kind) {
                          if (kind != null) {
                            _edit(() => _audienceKind = kind);
                          }
                        },
                      ),
                      if (_audienceKind ==
                          OrganizerMomentAudienceKind.eventParticipants)
                        CatchField.toggle(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentSignedUpOnly,
                          contractExemption:
                              'Toggle derives the eventParticipants statuses array; signedUp is the only supported status today.',
                          value: _participantsSignedUp,
                          onChanged: _busy
                              ? null
                              : (v) => _edit(() => _participantsSignedUp = v),
                        ),
                      if (_audienceKind ==
                          OrganizerMomentAudienceKind.functionGuests) ...[
                        CatchChoiceField<String>(
                          key: const ValueKey('moment-audience-function'),
                          label: l.hostMomentFunction,
                          value: _audienceFunctionId,
                          options: choices.functions(_audienceFunctionId),
                          onChanged: _busy
                              ? null
                              : (id) => _edit(() => _audienceFunctionId = id),
                        ),
                        CatchField<OrganizerMomentRsvpState>.choices(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentRsvp,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadAudienceRsvpItems,
                          contractValueBuilder: (state) => state.name,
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
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                          onSelectionChanged: (selection) =>
                              _edit(() => _audienceRsvp = selection),
                        ),
                        CatchField.toggle(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentHouseholdDedupe,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadAudienceHouseholdDedupe,
                          value: _householdDedupe,
                          onChanged: _busy
                              ? null
                              : (v) => _edit(() => _householdDedupe = v),
                        ),
                        CatchField.toggle(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-audience-travel-lead'),
                          title: l.hostMomentTravelTimeLead,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadAudienceTravelTimeLead,
                          value: _travelTimeLead,
                          onChanged: _busy
                              ? null
                              : (v) => _edit(() => _travelTimeLead = v),
                        ),
                      ],
                      if (_audienceKind ==
                          OrganizerMomentAudienceKind.households)
                        CatchField.toggle(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentRsvpPendingOnly,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadAudienceRsvpPendingOnly,
                          value: _rsvpPendingOnly,
                          onChanged: _busy
                              ? null
                              : (v) => _edit(() => _rsvpPendingOnly = v),
                        ),
                      if (_audienceKind ==
                          OrganizerMomentAudienceKind.staffDuty) ...[
                        CatchField<String>.select(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-audience-duty'),
                          title: l.hostMomentDuty,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadAudienceDuty,
                          contractValueBuilder: (duty) => duty,
                          values: _duties.names,
                          itemLabelBuilder: (duty) => _duties.label(l, duty),
                          value: _audienceDuty,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                          onChanged: (duty) =>
                              _edit(() => _audienceDuty = duty),
                        ),
                        // Event staff hold a role for the whole event, so
                        // places narrow only a program's duties.
                        if (_duties.forProgram && places.isNotEmpty)
                          CatchField<String>.control(
                            copy: catchFieldCopy(l),
                            key: const ValueKey('moment-audience-scopes'),
                            title: l.hostMomentPlaces,
                            contractExemption:
                                'Ids of functions, pickup points and hotels; none sends to every holder of the duty.',
                            body: _audienceScopeIds.isEmpty
                                ? l.hostMomentPlacesAll
                                : [
                                    for (final place in places)
                                      if (_audienceScopeIds.contains(
                                        place.value,
                                      ))
                                        place.label,
                                  ].join(', '),
                            icon: CatchIcons.location,
                            child: CatchChoiceInput<String>(
                              values: [for (final place in places) place.value],
                              itemLabelBuilder: (id) => places
                                  .firstWhere((place) => place.value == id)
                                  .label,
                              selected: _audienceScopeIds,
                              mode: CatchChipMode.multiple,
                              allowEmptySelection: true,
                              onChanged: _busy
                                  ? null
                                  : (ids) =>
                                        _edit(() => _audienceScopeIds = ids),
                            ),
                          ),
                      ],
                    ],
                  ),
                  CatchSection(
                    title: l.hostMomentActionSection,
                    children: [
                      CatchField<OrganizerMomentActionKind>.select(
                        copy: catchFieldCopy(l),
                        title: l.hostMomentAction,
                        contract: CatchContractConstraints
                            .upsertOrganizerMomentCallablePayloadActionKind,
                        contractValueBuilder: (kind) => kind.name,
                        values: momentActions(widget.scope, _actionKind),
                        itemLabelBuilder: (kind) => _actionLabel(l, kind),
                        value: _actionKind,
                        states: <WidgetState>{if (_busy) WidgetState.disabled},
                        onChanged: (kind) {
                          if (kind != null) _edit(() => _actionKind = kind);
                        },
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
                          onChanged: _busy
                              ? null
                              : (id) => _edit(() => _connectionId = id),
                        ),
                        CatchChoiceField<String>(
                          key: const ValueKey('moment-template'),
                          label: l.hostMomentTemplate,
                          value: _templateId,
                          options: choices.templates,
                          onChanged: _busy
                              ? null
                              : (id) => _edit(() => _templateId = id),
                        ),
                        CatchField.input(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-variables'),
                          title: l.hostMomentVariables,
                          contractExemption:
                              'Template substitutions; one key=value pair per line.',
                          controller: _variables,
                          minLines: 2,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                        ),
                      ],
                      if (_actionKind == OrganizerMomentActionKind.push) ...[
                        CatchField.input(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-notification-type'),
                          title: l.hostMomentNotificationType,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadActionNotificationType,
                          controller: _notificationType,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                        ),
                        CatchField.input(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-preference-key'),
                          title: l.hostMomentPreferenceKey,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadActionPreferenceKey,
                          controller: _preferenceKey,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                        ),
                      ],
                      if (_actionKind ==
                          OrganizerMomentActionKind.staffAttention) ...[
                        CatchField<String>.select(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-action-duty'),
                          title: l.hostMomentDuty,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadActionDuty,
                          contractValueBuilder: (duty) => duty,
                          values: _duties.names,
                          itemLabelBuilder: (duty) => _duties.label(l, duty),
                          value: _actionDuty,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                          onChanged: (duty) => _edit(() => _actionDuty = duty),
                        ),
                        CatchField<OrganizerMomentAttentionSeverity>.select(
                          copy: catchFieldCopy(l),
                          title: l.hostMomentSeverity,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadActionSeverity,
                          contractValueBuilder: (severity) => severity.name,
                          values: OrganizerMomentAttentionSeverity.values,
                          itemLabelBuilder: (severity) => switch (severity) {
                            OrganizerMomentAttentionSeverity.info =>
                              l.hostMomentSeverityInfo,
                            OrganizerMomentAttentionSeverity.warning =>
                              l.hostMomentSeverityWarning,
                            OrganizerMomentAttentionSeverity.urgent =>
                              l.hostMomentSeverityUrgent,
                          },
                          value: _severity,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                          onChanged: (severity) {
                            if (severity != null) {
                              _edit(() => _severity = severity);
                            }
                          },
                        ),
                        CatchField.input(
                          copy: catchFieldCopy(l),
                          key: const ValueKey('moment-title-template'),
                          title: l.hostMomentTitleTemplate,
                          contract: CatchContractConstraints
                              .upsertOrganizerMomentCallablePayloadActionTitleTemplate,
                          controller: _titleTemplate,
                          states: <WidgetState>{
                            if (_busy) WidgetState.disabled,
                          },
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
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
        int.tryParse(_offset.text.trim()) == null) {
      return l.hostMomentOffsetInvalid;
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
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final invalid = _validate();
    if (invalid != null) {
      setState(() => _validation = invalid);
      return;
    }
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
        setState(() {
          _error = error;
          _retryError = _save;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
