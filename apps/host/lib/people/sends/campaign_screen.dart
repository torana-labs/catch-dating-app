import 'dart:async';

import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_campaign_policy.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/sends/sends_detail_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _HostCampaignMessageClass {
  eventFollowUp('eventFollowUp'),
  organizerUpdate('organizerUpdate'),
  organizerPromotion('organizerPromotion');

  const _HostCampaignMessageClass(this.wireValue);

  final String wireValue;
}

enum _HostInviteDestination {
  catchEvent('catchEvent'),
  eventRuntime('eventRuntime'),
  externalBooking('externalBooking');

  const _HostInviteDestination(this.wireValue);

  final String wireValue;
}

/// The typed field here whose length the server limits.
enum _CampaignField { name }

/// A saved-audience WhatsApp Business campaign: name, message type, send
/// now or at a time, the saved audience, the approved template, the linked
/// event and invite destination when the template carries an invite, the
/// template's values, then Preview campaign. Once saved, the report with
/// Approve, Send now, Refresh, Cancel and New campaign stands over what it
/// says.
///
/// It reads [hostMessagingSetupProvider], the saved audiences and the
/// organizer's events, and runs the existing campaign commands on
/// [hostAudienceControllerProvider].
class HostCampaignScreen extends ConsumerStatefulWidget {
  const HostCampaignScreen({
    super.key,
    required this.organizer,
    this.initialSavedAudienceId,
    this.onBusyChanged,
    this.header,
  });

  final Organizer organizer;
  final String? initialSavedAudienceId;
  final ValueChanged<bool>? onBusyChanged;

  /// The pane's header, beside the list of sends.
  final Widget? header;

  @override
  ConsumerState<HostCampaignScreen> createState() => _HostCampaignScreenState();
}

class _HostCampaignScreenState extends ConsumerState<HostCampaignScreen>
    with FormDraftKeeping {
  String _name = '';

  /// What was typed for each of the template's blanks, by its name.
  final Map<String, String> _variables = {};
  HostSavedAudienceSummary? _selectedAudience;
  _HostCampaignMessageClass _messageClass =
      _HostCampaignMessageClass.organizerPromotion;
  HostWhatsappTemplate? _selectedTemplate;
  Event? _selectedEvent;
  _HostInviteDestination? _inviteDestination;
  HostCampaign? _campaign;
  DateTime? _scheduledAt;
  String? _scheduleError;

  /// The draft is being saved and counted.
  bool _previewing = false;

  /// What runs on the saved campaign.
  HostCampaignAction? _running;
  Object? _error;

  /// Something the campaign needs is still empty.
  bool _incomplete = false;

  bool get _busy => _previewing || _running != null;

  /// Picked last time, until the lists they are in have loaded.
  String? _keptTemplateId;
  String? _keptAudienceId;

  @override
  Map<String, Object?>? get draftValues {
    final variables = {
      for (final MapEntry(:key, :value) in _variables.entries)
        if (value.trim().isNotEmpty) key: value,
    };
    // Preview keeps it with the organizer from then on.
    if (_campaign != null || (_name.trim().isEmpty && variables.isEmpty)) {
      return null;
    }
    return {
      'name': _name,
      'type': _messageClass.wireValue,
      'templateId': ?(_selectedTemplate?.templateId ?? _keptTemplateId),
      'audienceId': ?(_selectedAudience?.audienceId ?? _keptAudienceId),
      'scheduledAt': ?_scheduledAt?.millisecondsSinceEpoch,
      'variables': variables,
    };
  }

  @override
  void restoreDraft(Map<String, Object?> values) => setState(() {
    if (values['name'] case final String name) _name = name;
    _messageClass = _HostCampaignMessageClass.values.firstWhere(
      (type) => type.wireValue == values['type'],
      orElse: () => _messageClass,
    );
    if (values['templateId'] case final String id) _keptTemplateId = id;
    if (values['audienceId'] case final String id
        when widget.initialSavedAudienceId == null) {
      _keptAudienceId = id;
    }
    if (values['scheduledAt'] case final int at) {
      final scheduled = DateTime.fromMillisecondsSinceEpoch(at);
      if (scheduled.isAfter(DateTime.now())) _scheduledAt = scheduled;
    }
    if (values['variables'] case final Map<String, Object?> variables) {
      for (final MapEntry(:key, :value) in variables.entries) {
        if (value is String) _variables[key] = value;
      }
    }
  });

  /// A change in the form, which is part of the draft too.
  void _edit(VoidCallback change) {
    setState(() {
      change();
      _incomplete = false;
      _error = null;
    });
    keepDraft();
  }

  @override
  void didUpdateWidget(covariant HostCampaignScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.organizer.id != widget.organizer.id ||
        oldWidget.initialSavedAudienceId != widget.initialSavedAudienceId) {
      _campaign = null;
      _scheduledAt = null;
      _scheduleError = null;
      _selectedTemplate = null;
      _selectedAudience = null;
      _keptTemplateId = null;
      _keptAudienceId = null;
      leaveDraft();
      _variables.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    watchDraft('campaign/${widget.organizer.id}');
    final messaging = catchAsyncStateFromAsyncValue(
      ref.watch(hostMessagingSetupProvider(widget.organizer.id)),
    );
    final savedAudiences = catchAsyncStateFromAsyncValue(
      ref.watch(hostAllSavedAudienceSummariesProvider(widget.organizer.id)),
    );
    final events =
        catchAsyncStateFromAsyncValue(
          ref.watch(watchEventsForOrganizerProvider(widget.organizer.id)),
        ).value?.where((event) => !event.isCancelled).toList(growable: false) ??
        const <Event>[];
    final setup = messaging.value;
    final connection = setup?.connection;
    final templates = setup?.approvedTemplates ?? const [];
    final audiences = savedAudiences.value?.audiences ?? const [];
    final failed = CatchErrorState(
      title: l10n.hostSendsCampaignFormErrorTitle,
      message: l10n.hostPeopleMessagesErrorBody,
      retryLabel: l10n.hostPeopleRetry,
      onRetry: () => ref
        ..invalidate(hostMessagingSetupProvider(widget.organizer.id))
        ..invalidate(
          hostAllSavedAudienceSummariesProvider(widget.organizer.id),
        ),
    );
    final settings = [
      CatchButton(
        label: l10n.hostSendsSettings,
        onPressed: () => context.pushNamed(
          Routes.hostOrganizerMessagingScreen.name,
          pathParameters: {'organizerId': widget.organizer.id},
        ),
      ),
    ];
    return CatchFormScope(
      limits: {
        _CampaignField.name: CatchContractConstraints
            .upsertOrganizerCampaignCallablePayloadName
            .limits,
        HostWhatsappTemplate: const CatchFieldLimits(maxLength: 240),
      },
      child: CatchDataBody<_CampaignChoices>(
        header: widget.header,
        lane: CatchPageBodySize.reading,
        data: setup == null
            ? messaging.hasError
                  ? CatchData.failed(failed)
                  : const CatchData.loading()
            : connection == null || !connection.isActive
            ? CatchData.empty(
                CatchEmptyState(
                  key: const ValueKey<String>('host-campaign-needs-sender'),
                  icon: CatchIcons.chat,
                  message: l10n.hostsHostAudienceCampaignNeedsActiveSender,
                  actions: settings,
                ),
              )
            : templates.isEmpty
            ? CatchData.empty(
                CatchEmptyState(
                  key: const ValueKey<String>('host-campaign-needs-template'),
                  icon: CatchIcons.chat,
                  message: l10n.hostsHostAudienceCampaignNeedsTemplate,
                  actions: settings,
                ),
              )
            : savedAudiences.status == CatchAsyncStatus.error
            ? CatchData.failed(failed)
            : savedAudiences.status == CatchAsyncStatus.loading
            ? const CatchData.loading()
            : audiences.isEmpty
            ? CatchData.empty(
                CatchEmptyState(
                  key: const ValueKey<String>('host-campaign-no-audience'),
                  icon: CatchIcons.people,
                  title: l10n.hostSavedAudiencesEmptyTitle,
                  message: l10n.hostSavedAudiencesEmptyBody,
                ),
              )
            : CatchData.ready((templates: templates, audiences: audiences)),
        sample: _campaignSample,
        sectionsBuilder: (choices) {
          final (:templates, :audiences) = choices;
          final template =
              _selectedTemplate ??
              templates.firstWhere(
                (template) => template.templateId == _keptTemplateId,
                orElse: () => templates.first,
              );
          final audience = _audienceIn(
            audiences,
            _selectedAudience,
            widget.initialSavedAudienceId ?? _keptAudienceId,
          );
          final event = events
              .where((event) => event.id == _selectedEvent?.id)
              .firstOrNull;
          final invites = hostCampaignTemplateUsesInvite(template);
          final destination = event == null
              ? null
              : _inviteDestination ?? _destinationsFor(event).first;
          final blanks = [
            for (final name in template.variableNames)
              if (!hostCampaignIsInviteVariable(name)) name,
          ];
          final delivery = switch (_scheduledAt) {
            final at? => AppTimeFormatters.dateTime(at),
            null => l10n.hostSendsSendNow,
          };
          String templateName(HostWhatsappTemplate template) =>
              '${template.name} · ${template.language}';
          String eventName(Event event) =>
              '${event.title} · ${AppTimeFormatters.weekdayDayMonth(event.startTime)}';
          if (_campaign case final campaign?) {
            // Saved and counted: what it says can't change any more.
            return [
              HostSendsCampaignSection(
                campaign: campaign,
                running: _running,
                error: _error,
                canCancel: !const {
                  'cancelled',
                  'completed',
                  'partiallyFailed',
                }.contains(campaign.status),
                onAction: (action) => unawaited(_act(action, campaign)),
              ),
              CatchSection(
                children: [
                  for (final (label, value) in [
                    (l10n.hostsHostAudienceCampaignName, _name.trim()),
                    (
                      l10n.hostsHostAudienceMessageType,
                      _messageClassLabel(context, _messageClass),
                    ),
                    (l10n.hostSendsDeliveryTime, delivery),
                    (l10n.hostsHostAudienceRecipients, audience?.name),
                    (l10n.hostsHostAudienceTemplate, templateName(template)),
                    if (invites && event != null) ...[
                      (l10n.hostsHostAudienceLinkedEvent, eventName(event)),
                      (
                        l10n.hostsHostAudienceInviteDestination,
                        _inviteDestinationLabel(context, destination!),
                      ),
                    ],
                    for (final name in blanks) (name, _variables[name]?.trim()),
                  ])
                    CatchFactRow(label: label, value: value),
                ],
              ),
            ];
          }
          return [
            CatchSection(
              children: [
                CatchTextField(
                  key: const ValueKey<String>('host-campaign-name'),
                  field: _CampaignField.name,
                  label: l10n.hostsHostAudienceCampaignName,
                  example: l10n.hostsHostAudienceCampaignNameExample,
                  value: _name,
                  onChanged: (name) => _edit(() => _name = name),
                ),
                CatchChoiceField<_HostCampaignMessageClass>(
                  label: l10n.hostsHostAudienceMessageType,
                  value: _messageClass,
                  options: [
                    for (final value in _HostCampaignMessageClass.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: _messageClassLabel(context, value),
                      ),
                  ],
                  onChanged: (value) => _edit(() => _messageClass = value!),
                ),
                CatchPickerField(
                  key: const ValueKey<String>('host-campaign-schedule'),
                  label: l10n.hostSendsDeliveryTime,
                  text: _scheduledAt == null ? null : delivery,
                  placeholder: delivery,
                  icon: CatchIcons.event,
                  error: _scheduleError,
                  onOpen: _pickSchedule,
                  onClear: () => _edit(() {
                    _scheduledAt = null;
                    _scheduleError = null;
                  }),
                ),
                CatchChoiceField<String>(
                  key: const ValueKey<String>('host-campaign-audience'),
                  label: l10n.hostsHostAudienceRecipients,
                  value: audience?.audienceId,
                  help: audience == null ? null : _audienceSize(audience),
                  options: [
                    for (final audience in audiences)
                      CatchSelectionMenuItem(
                        value: audience.audienceId,
                        label: audience.name,
                        sublabel: _audienceSize(audience),
                      ),
                  ],
                  onChanged: (id) => _edit(
                    () => _selectedAudience = audiences.firstWhere(
                      (audience) => audience.audienceId == id,
                    ),
                  ),
                ),
                CatchChoiceField<String>(
                  label: l10n.hostsHostAudienceTemplate,
                  value: template.templateId,
                  options: [
                    for (final template in templates)
                      CatchSelectionMenuItem(
                        value: template.templateId,
                        label: templateName(template),
                      ),
                  ],
                  onChanged: (id) => _edit(() {
                    final picked = templates.firstWhere(
                      (template) => template.templateId == id,
                    );
                    _selectedTemplate = picked;
                    _variables.removeWhere(
                      (name, _) => !picked.variableNames.contains(name),
                    );
                    if (!hostCampaignTemplateUsesInvite(picked)) {
                      _selectedEvent = null;
                      _inviteDestination = null;
                    }
                  }),
                ),
                if (invites) ...[
                  CatchChoiceField<String>(
                    label: l10n.hostsHostAudienceLinkedEvent,
                    value: event?.id,
                    placeholder: l10n.hostsHostAudienceChooseEvent,
                    help: l10n.hostsHostAudienceLinkedEventHelp,
                    options: [
                      for (final event in events)
                        CatchSelectionMenuItem(
                          value: event.id,
                          label: eventName(event),
                        ),
                    ],
                    onChanged: (id) => _edit(() {
                      final picked = events.firstWhere(
                        (event) => event.id == id,
                      );
                      _selectedEvent = picked;
                      _inviteDestination = _destinationsFor(picked).first;
                    }),
                  ),
                  if (event != null)
                    CatchChoiceField<_HostInviteDestination>(
                      label: l10n.hostsHostAudienceInviteDestination,
                      value: destination,
                      help: event.isExternalCompanion
                          ? l10n.hostsHostAudienceExternalAttributionExplanation
                          : l10n.hostsHostAudienceCatchAttributionExplanation,
                      options: [
                        for (final value in _destinationsFor(event))
                          CatchSelectionMenuItem(
                            value: value,
                            label: _inviteDestinationLabel(context, value),
                          ),
                      ],
                      onChanged: (value) =>
                          _edit(() => _inviteDestination = value),
                    ),
                ],
                for (final name in blanks)
                  CatchTextField(
                    key: ValueKey<String>('host-campaign-blank-$name'),
                    // No contract: the template names its own blanks, and the
                    // contract limits the set of them, not each one.
                    field: HostWhatsappTemplate,
                    label: name,
                    value: _variables[name] ?? '',
                    onChanged: (value) => _edit(() => _variables[name] = value),
                  ),
              ],
            ),
            CatchStack(
              children: [
                if (_incomplete)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: l10n.hostsHostAudienceCompleteCampaign,
                  )
                else if (_error case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.organizer,
                  ),
                CatchButton(
                  key: const ValueKey<String>('host-campaign-preview'),
                  label: l10n.hostsHostAudiencePreviewCampaign,
                  fullWidth: true,
                  status: _previewing
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () => unawaited(
                    _saveAndPreview(connection!, template, audience),
                  ),
                ),
              ],
            ),
          ];
        },
      ),
    );
  }

  String? _audienceSize(HostSavedAudienceSummary audience) =>
      switch (audience.lastPreviewMatchCount) {
        final count? => context.l10n.hostSavedAudienceSize(count: count),
        null => null,
      };

  Future<void> _saveAndPreview(
    HostWhatsappConnection connection,
    HostWhatsappTemplate template,
    HostSavedAudienceSummary? audience,
  ) async {
    if (_busy) return;
    final variables = {
      for (final name in template.variableNames)
        if (!hostCampaignIsInviteVariable(name))
          name: _variables[name]?.trim() ?? '',
    };
    final event = hostCampaignTemplateUsesInvite(template)
        ? _selectedEvent
        : null;
    final late = !(_scheduledAt?.isAfter(DateTime.now()) ?? true);
    final incomplete =
        _name.trim().isEmpty ||
        audience == null ||
        variables.values.any((value) => value.isEmpty) ||
        (hostCampaignTemplateUsesInvite(template) && event == null);
    setState(() {
      _scheduleError = late
          ? context.l10n.hostsHostAudienceBlockerSchedule
          : null;
      _incomplete = incomplete;
    });
    if (late || incomplete) return;
    final drop = dropDraft;
    await _run((commands) async {
      final campaign = await commands.saveAndPreviewCampaign(
        organizerId: widget.organizer.id,
        draft: HostCampaignDraft(
          requestId: '${DateTime.now().microsecondsSinceEpoch}-host',
          name: _name.trim(),
          messageClass: _messageClass.wireValue,
          savedAudienceId: audience.audienceId,
          connectionId: connection.connectionId,
          templateId: template.templateId,
          templateVariables: variables,
          eventId: event?.id,
          inviteDestinationKind: event == null
              ? null
              : (_inviteDestination ?? _destinationsFor(event).first).wireValue,
          scheduledAt: _scheduledAt,
        ),
      );
      await drop();
      return campaign;
    });
  }

  Future<void> _act(HostCampaignAction action, HostCampaign campaign) async {
    final organizerId = widget.organizer.id;
    switch (action) {
      case HostCampaignAction.approve:
        await _run(
          (commands) => commands.approveCampaign(
            organizerId: organizerId,
            campaign: campaign,
          ),
          action: action,
        );
      case HostCampaignAction.send:
        await _run(
          (commands) => commands.dispatchCampaign(
            organizerId: organizerId,
            campaign: campaign,
          ),
          action: action,
        );
      case HostCampaignAction.cancel:
        await _run(
          (commands) => commands.cancelCampaign(
            organizerId: organizerId,
            campaign: campaign,
          ),
          action: action,
        );
      case HostCampaignAction.refresh:
        await _run(
          (commands) => commands.getCampaignReport(
            organizerId: organizerId,
            campaignId: campaign.campaignId,
          ),
          action: action,
        );
      case HostCampaignAction.newCampaign:
        setState(() {
          _campaign = null;
          _error = null;
          _name = '';
          _selectedEvent = null;
          _inviteDestination = null;
          _scheduledAt = null;
          _scheduleError = null;
        });
    }
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final initial = _scheduledAt ?? now.add(const Duration(hours: 1));
    final date = await showCatchDatePicker(
      copy: catchDatePickerCopy(context.l10n),
      context: context,
      initialDate: initial,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateUtils.dateOnly(now.add(const Duration(days: 365))),
      title: context.l10n.hostSendsSchedule,
    );
    if (date == null || !mounted) return;
    final time = await showCatchTimePicker(
      copy: catchTimePickerCopy(context.l10n),
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      title: context.l10n.hostSendsSchedule,
    );
    if (time == null || !mounted) return;
    final scheduledAt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    _edit(() {
      _scheduledAt = scheduledAt;
      _scheduleError = scheduledAt.isAfter(DateTime.now())
          ? null
          : context.l10n.hostsHostAudienceBlockerSchedule;
    });
  }

  /// Runs one command and shows the campaign it gives back: [action] on the
  /// saved one, or the first save. Why it failed stays over the buttons.
  Future<void> _run(
    Future<HostCampaign> Function(HostAudienceController commands) command, {
    HostCampaignAction? action,
  }) async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _previewing = action == null;
      _running = action;
      _error = null;
    });
    widget.onBusyChanged?.call(true);
    try {
      // provider-graph: ownership-widget-async-callback:_HostCampaignScreenState._run:await:command watch CAT156 -- Each command is a hostAudienceControllerProvider campaign command; this method holds only the local busy flag, why it failed, and the campaign the report shows.
      final campaign = await command(ref.read(hostAudienceControllerProvider));
      if (mounted) setState(() => _campaign = campaign);
    } on Object catch (error) {
      if (mounted) setState(() => _error = writeFailure(error));
    } finally {
      if (mounted) {
        setState(() {
          _previewing = false;
          _running = null;
        });
      }
      widget.onBusyChanged?.call(false);
    }
  }
}

/// What the lists of a campaign's form hold.
typedef _CampaignChoices = ({
  List<HostWhatsappTemplate> templates,
  List<HostSavedAudienceSummary> audiences,
});

/// What a campaign's form loads as; nobody ever reads it.
final _CampaignChoices _campaignSample = (
  templates: [
    const HostWhatsappTemplate(
      templateId: 'sample',
      name: CatchSkeleton.sampleRecordTitle,
      language: 'en',
      category: 'MARKETING',
      status: 'APPROVED',
      variableNames: [],
      hasMediaHeader: false,
      buttonKinds: [],
    ),
  ],
  audiences: [
    HostSavedAudienceSummary(
      organizerId: 'sample',
      audienceId: 'sample',
      name: CatchSkeleton.sampleRecordTitle,
      status: 'active',
      isStatic: false,
      revision: 0,
      lastPreviewMatchCount: 20,
      lastPreviewAt: DateTime(2026),
      updatedAt: DateTime(2026),
    ),
  ],
);

HostSavedAudienceSummary? _audienceIn(
  List<HostSavedAudienceSummary> audiences,
  HostSavedAudienceSummary? selected,
  String? initialAudienceId,
) {
  final requestedId = selected?.audienceId ?? initialAudienceId;
  if (requestedId != null) {
    for (final audience in audiences) {
      if (audience.audienceId == requestedId) return audience;
    }
  }
  return audiences.isEmpty ? null : audiences.first;
}

String _messageClassLabel(
  BuildContext context,
  _HostCampaignMessageClass value,
) => switch (value) {
  _HostCampaignMessageClass.eventFollowUp =>
    context.l10n.hostsHostAudienceMessageFollowUp,
  _HostCampaignMessageClass.organizerUpdate =>
    context.l10n.hostsHostAudienceMessageUpdate,
  _HostCampaignMessageClass.organizerPromotion =>
    context.l10n.hostsHostAudienceMessagePromotion,
};

List<_HostInviteDestination> _destinationsFor(Event event) {
  final destinations = <_HostInviteDestination>[];
  if (event.isExternalCompanion &&
      event.eventOrigin?.externalEventUrl?.isNotEmpty == true) {
    destinations.add(_HostInviteDestination.externalBooking);
  } else {
    destinations.add(_HostInviteDestination.catchEvent);
  }
  if (event.hasWebRuntime) {
    destinations.add(_HostInviteDestination.eventRuntime);
  }
  return destinations;
}

String _inviteDestinationLabel(
  BuildContext context,
  _HostInviteDestination value,
) => switch (value) {
  _HostInviteDestination.catchEvent =>
    context.l10n.hostsHostAudienceDestinationCatchPage,
  _HostInviteDestination.eventRuntime =>
    context.l10n.hostsHostAudienceDestinationRuntime,
  _HostInviteDestination.externalBooking =>
    context.l10n.hostsHostAudienceDestinationExternal,
};
