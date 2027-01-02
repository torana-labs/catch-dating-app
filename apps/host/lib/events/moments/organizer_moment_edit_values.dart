part of 'organizer_moments_screen.dart';

/// What the form says: the values a phone keeps of it, and the parts of the
/// moment it saves.
extension _OrganizerMomentEditValues on _OrganizerMomentEditScreenState {
  Map<String, Object?> get _values => {
    for (final MapEntry(:key, :value) in _texts.entries) key: value.text,
    'initiationKind': _initiationKind.name,
    'scheduledAt': _scheduledAt?.millisecondsSinceEpoch,
    'anchorKind': _anchorKind.name,
    'anchorFunctionId': _anchorFunctionId,
    'offset': _offsetMinutes,
    'triggerKind': _triggerKind.name,
    'triggerFunctionId': _triggerFunctionId,
    'sense': _sense.name,
    'audienceKind': _audienceKind.name,
    'guests': _guests.name,
    'audienceRsvp': [for (final state in _audienceRsvp) state.name],
    'householdDedupe': _householdDedupe,
    'travelTimeLead': _travelTimeLead,
    'rsvpPendingOnly': _rsvpPendingOnly,
    'audienceFunctionId': _audienceFunctionId,
    'audienceDuty': _audienceDuty,
    'audienceScopeIds': [..._audienceScopeIds],
    'actionKind': _actionKind.name,
    'connectionId': _connectionId,
    'templateId': _templateId,
    'notificationType': _notificationType,
    'actionDuty': _actionDuty,
    'severity': _severity.name,
  };

  /// Puts [values] from last time into the form.
  void _putBack(Map<String, Object?> values) {
    T kept<T extends Enum>(String key, List<T> all, T now) =>
        all.asNameMap()[values[key]] ?? now;
    String? picked(String key, String? now) =>
        values.containsKey(key) ? values[key] as String? : now;
    bool on(String key, bool now) => values[key] as bool? ?? now;
    for (final MapEntry(:key, value: controller) in _texts.entries) {
      if (values[key] case final String text) controller.text = text;
    }
    _initiationKind = kept(
      'initiationKind',
      OrganizerMomentInitiationKind.values,
      _initiationKind,
    );
    if (values['scheduledAt'] case final int at) {
      _scheduledAt = DateTime.fromMillisecondsSinceEpoch(at);
    }
    _anchorKind = kept(
      'anchorKind',
      OrganizerMomentAnchorKind.values,
      _anchorKind,
    );
    _anchorFunctionId = picked('anchorFunctionId', _anchorFunctionId);
    // A phone may still keep it as the text that used to be typed.
    _offsetMinutes = int.tryParse('${values['offset']}') ?? _offsetMinutes;
    _triggerFunctionId = picked('triggerFunctionId', _triggerFunctionId);
    _triggerKind = kept(
      'triggerKind',
      OrganizerMomentTriggerKind.values,
      _triggerKind,
    );
    _sense = kept('sense', OrganizerMomentSense.values, _sense);
    _audienceKind = kept(
      'audienceKind',
      OrganizerMomentAudienceKind.values,
      _audienceKind,
    );
    // A phone may still keep the switch this choice used to be.
    if (values['participantsCame'] == true) _guests = MomentGuests.came;
    _guests = kept('guests', MomentGuests.values, _guests);
    if (values['audienceRsvp'] case final List<Object?> names) {
      _audienceRsvp = {
        for (final name in names)
          ?OrganizerMomentRsvpState.values.asNameMap()[name],
      };
    }
    _householdDedupe = on('householdDedupe', _householdDedupe);
    _travelTimeLead = on('travelTimeLead', _travelTimeLead);
    _rsvpPendingOnly = on('rsvpPendingOnly', _rsvpPendingOnly);
    _audienceFunctionId = picked('audienceFunctionId', _audienceFunctionId);
    if (values['audienceScopeIds'] case final List<Object?> ids) {
      _audienceScopeIds = {...ids.whereType<String>()};
    }
    if (values['audienceDuty'] case final String duty) {
      _audienceDuty = _duties.known(duty);
    }
    _actionKind = kept(
      'actionKind',
      OrganizerMomentActionKind.values,
      _actionKind,
    );
    _connectionId = picked('connectionId', _connectionId);
    _templateId = picked('templateId', _templateId);
    _notificationType = picked('notificationType', _notificationType);
    if (values['actionDuty'] case final String duty) {
      _actionDuty = _duties.known(duty);
    }
    _severity = kept(
      'severity',
      OrganizerMomentAttentionSeverity.values,
      _severity,
    );
  }

  String? _requiredId(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  OrganizerMomentInitiation _buildInitiation() => switch (_initiationKind) {
    OrganizerMomentInitiationKind.manual => const OrganizerMomentInitiation(
      kind: OrganizerMomentInitiationKind.manual,
    ),
    OrganizerMomentInitiationKind.scheduled => OrganizerMomentInitiation(
      kind: OrganizerMomentInitiationKind.scheduled,
      atMillis: _scheduledAt!.millisecondsSinceEpoch,
    ),
    OrganizerMomentInitiationKind.anchored => OrganizerMomentInitiation(
      kind: OrganizerMomentInitiationKind.anchored,
      anchorKind: _anchorKind,
      anchorId: switch (_anchorKind) {
        OrganizerMomentAnchorKind.functionStart ||
        OrganizerMomentAnchorKind.functionEnd => _anchorFunctionId,
        // One guest's journey, which a host never picks.
        OrganizerMomentAnchorKind.travelLegTime =>
          widget.initialMoment?.initiation.anchorId,
        OrganizerMomentAnchorKind.scopeStart ||
        OrganizerMomentAnchorKind.scopeEnd ||
        OrganizerMomentAnchorKind.rsvpDeadline => null,
      },
      offsetMinutes: _offsetMinutes,
    ),
    OrganizerMomentInitiationKind.triggered => OrganizerMomentInitiation(
      kind: OrganizerMomentInitiationKind.triggered,
      triggerKind: _triggerKind,
      functionId: _triggerFunctionId,
    ),
  };

  OrganizerMomentAudience _buildAudience() => switch (_audienceKind) {
    OrganizerMomentAudienceKind.subject => const OrganizerMomentAudience(
      kind: OrganizerMomentAudienceKind.subject,
    ),
    OrganizerMomentAudienceKind.eventParticipants => OrganizerMomentAudience(
      kind: OrganizerMomentAudienceKind.eventParticipants,
      statuses: _guests.statuses,
    ),
    OrganizerMomentAudienceKind.functionGuests => OrganizerMomentAudience(
      kind: OrganizerMomentAudienceKind.functionGuests,
      functionId: _audienceFunctionId,
      rsvp: _audienceRsvp.toList(growable: false),
      householdDedupe: _householdDedupe,
      travelTimeLead: _travelTimeLead,
    ),
    OrganizerMomentAudienceKind.households => OrganizerMomentAudience(
      kind: OrganizerMomentAudienceKind.households,
      rsvpPendingOnly: _rsvpPendingOnly,
    ),
    OrganizerMomentAudienceKind.staffDuty => OrganizerMomentAudience(
      kind: OrganizerMomentAudienceKind.staffDuty,
      duty: _audienceDuty,
      scopeIds: _duties.forProgram ? [..._audienceScopeIds] : const [],
    ),
  };

  OrganizerMomentAction _buildAction() => switch (_actionKind) {
    OrganizerMomentActionKind.sendTemplate => OrganizerMomentAction(
      kind: OrganizerMomentActionKind.sendTemplate,
      connectionId: _connectionId,
      templateId: _templateId,
      // The server fills a message in by itself; an old one keeps what it has.
      variables: widget.initialMoment?.action.variables ?? const {},
    ),
    OrganizerMomentActionKind.push => OrganizerMomentAction(
      kind: OrganizerMomentActionKind.push,
      notificationType: _notificationType,
      // A kind left as it was keeps the setting it was saved with.
      preferenceKey:
          _notificationType == widget.initialMoment?.action.notificationType
          ? widget.initialMoment?.action.preferenceKey
          : MomentNotification.fromName(_notificationType)?.setting,
    ),
    OrganizerMomentActionKind.staffAttention => OrganizerMomentAction(
      kind: OrganizerMomentActionKind.staffAttention,
      duty: _actionDuty,
      severity: _severity,
      titleTemplate: _requiredId(_titleTemplate),
    ),
  };
}
