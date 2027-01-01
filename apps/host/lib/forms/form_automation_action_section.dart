import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/forms/form_automation_labels.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum HostFormAutomationField { name, webhookUrl }

final hostFormAutomationLimits = <Object, CatchFieldLimits>{
  HostFormAutomationField.name: CatchContractConstraints
      .createOrganizerFormAutomationCallablePayloadName
      .limits,
  HostFormAutomationField.webhookUrl: CatchContractConstraints
      .createOrganizerFormAutomationCallablePayloadActionsItemsWebhookUrl
      .limits
      .needed,
};

/// One step of a rule being edited: its kind and the setting that kind
/// needs (a tag, an event, a webhook, or a draft message to hand off to).
class HostFormAutomationActionDraft {
  HostFormAutomationActionDraft(this.id);

  factory HostFormAutomationActionDraft.fromAction(
    HostFormAutomationAction action,
  ) => HostFormAutomationActionDraft(action.actionId)
    ..kind = action.kind
    ..tagId = action.tagId
    ..eventId = action.eventId
    ..url = action.webhookUrl ?? ''
    ..originalUrl = action.webhookUrl
    ..keepSecret = action.webhookSecretConfigured
    ..campaignId = action.campaignId
    ..campaignRevision = action.campaignRevision;

  /// The step a phone kept from last time. A kept step has no webhook
  /// secret: that is typed again.
  static HostFormAutomationActionDraft? kept(Object? values) {
    if (values case {
      'id': final String id,
      'kind': final String kind,
    } when HostFormAutomationActionKind.values.asNameMap()[kind] != null) {
      final keptUrl = values['url'];
      return HostFormAutomationActionDraft(id)
        ..kind = HostFormAutomationActionKind.values.byName(kind)
        ..tagId = values['tagId'] as String?
        ..eventId = values['eventId'] as String?
        ..url = keptUrl is String ? keptUrl : ''
        ..originalUrl = values['originalUrl'] as String?
        ..keepSecret = values['keepSecret'] == true
        ..campaignId = values['campaignId'] as String?
        ..campaignRevision = values['campaignRevision'] as int?;
    }
    return null;
  }

  final String id;
  HostFormAutomationActionKind kind = HostFormAutomationActionKind.notifyTeam;
  String? tagId;
  String? eventId;
  String? campaignId;
  String url = '';
  String secret = '';

  /// The webhook URL the rule was saved with; a blank secret keeps the
  /// saved one only while the URL is unchanged.
  String? originalUrl;
  int? campaignRevision;
  bool keepSecret = false;
  bool loadingMessage = false;

  /// Why the chosen message draft could not be read.
  Object? messageError;

  bool get urlFits => isHostAutomationWebhookUrl(url);

  bool get secretFits => secret.isEmpty
      ? keepSecret && url.trim() == originalUrl
      : secret.length >= 32 && secret.length <= 256;

  /// The step has every setting its kind needs.
  bool get complete => switch (kind) {
    HostFormAutomationActionKind.addOrganizerTag => tagId != null,
    HostFormAutomationActionKind.proposeEventAttendee => eventId != null,
    HostFormAutomationActionKind.campaignHandoff =>
      campaignId != null && campaignRevision != null && !loadingMessage,
    HostFormAutomationActionKind.signedWebhook => urlFits && secretFits,
    _ => true,
  };

  /// A new kind starts with none of the old kind's settings.
  void changeKind(HostFormAutomationActionKind value) {
    kind = value;
    tagId = null;
    eventId = null;
    campaignId = null;
    campaignRevision = null;
    messageError = null;
    loadingMessage = false;
    url = '';
    secret = '';
    originalUrl = null;
    keepSecret = false;
  }

  Map<String, Object?> toJson() => {
    'actionId': id,
    'kind': kind.name,
    'tagId': tagId,
    'eventId': eventId,
    'webhookUrl': kind == HostFormAutomationActionKind.signedWebhook
        ? url.trim()
        : null,
    'webhookSecret': secret.isEmpty ? null : secret,
    'channel': kind == HostFormAutomationActionKind.campaignHandoff
        ? 'whatsapp'
        : null,
    'campaignId': campaignId,
    'campaignRevision': campaignRevision,
  };

  /// What a phone may keep of the step: everything but the secret.
  Map<String, Object?> toKept() => {
    'id': id,
    'kind': kind.name,
    'tagId': tagId,
    'eventId': eventId,
    'url': url,
    'originalUrl': originalUrl,
    'keepSecret': keepSecret,
    'campaignId': campaignId,
    'campaignRevision': campaignRevision,
  };
}

/// One Then section: the step's kind and the setting it needs.
class HostFormAutomationActionSection extends StatelessWidget {
  const HostFormAutomationActionSection({
    super.key,
    required this.action,
    required this.trigger,
    required this.source,
    required this.messages,
    required this.showErrors,
    required this.onChanged,
    required this.onMessage,
    required this.onMoreMessages,
  });

  final HostFormAutomationActionDraft action;
  final HostFormAutomationTrigger trigger;
  final HostSavedAudienceFilterOptions source;

  /// Draft messages to hand off to; null until a step needs them.
  final HostAutomationMessagesState? messages;

  /// A save was tried, so what is missing says so.
  final bool showErrors;

  /// Changes the step in place.
  final ValueChanged<VoidCallback> onChanged;
  final ValueChanged<String> onMessage;
  final VoidCallback onMoreMessages;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final messages = this.messages;
    String? missing(Object? value) =>
        showErrors && value == null ? l10n.sharedValidationRequired : null;
    return CatchSection(
      title: l10n.hostAudienceAutomationThen,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchChoiceField<HostFormAutomationActionKind>(
          key: ValueKey('automation-action-${action.id}'),
          label: l10n.hostAutomationAction,
          value: action.kind,
          options: [
            for (final kind in hostFormAutomationAllowedActions(trigger))
              CatchSelectionMenuItem(
                value: kind,
                label: hostFormAutomationActionText(l10n, kind),
              ),
          ],
          onChanged: (kind) => onChanged(() => action.changeKind(kind!)),
        ),
        ...switch (action.kind) {
          HostFormAutomationActionKind.addOrganizerTag => [
            CatchChoiceField<String>(
              label: l10n.hostAutomationTag,
              value: source.tags.any((tag) => tag.tagId == action.tagId)
                  ? action.tagId
                  : null,
              error: missing(action.tagId),
              options: [
                for (final tag in source.tags)
                  CatchSelectionMenuItem(value: tag.tagId, label: tag.label),
              ],
              onChanged: (id) => onChanged(() => action.tagId = id),
            ),
          ],
          HostFormAutomationActionKind.proposeEventAttendee => [
            CatchChoiceField<String>(
              label: l10n.hostAutomationEvent,
              value: source.events.any((event) => event.id == action.eventId)
                  ? action.eventId
                  : null,
              error: missing(action.eventId),
              options: [
                for (final event in source.events)
                  CatchSelectionMenuItem(value: event.id, label: event.title),
              ],
              onChanged: (id) => onChanged(() => action.eventId = id),
            ),
          ],
          HostFormAutomationActionKind.signedWebhook => [
            CatchTextField(
              key: ValueKey('automation-url-${action.id}'),
              field: HostFormAutomationField.webhookUrl,
              label: l10n.hostAutomationWebhookUrl,
              help: l10n.hostAutomationWebhookHelp,
              error: showErrors && !action.urlFits
                  ? l10n.hostAutomationUrlInvalid
                  : null,
              mode: CatchTextFieldMode.web,
              value: action.url,
              onChanged: (url) => onChanged(() => action.url = url),
            ),
            // The kit's text field has no way to hide what is typed yet.
            CatchField.input(
              key: ValueKey('automation-secret-${action.id}'),
              copy: catchFieldCopy(l10n),
              title: l10n.hostAutomationWebhookSecret,
              contractExemption:
                  'Blank preserves an existing secret only for the same URL; '
                  'otherwise 32 through 256 characters are required by the '
                  'callable.',
              initialValue: action.secret,
              inputVariant: CatchTextInputVariant.obscured,
              helperText: l10n.hostAutomationSecretHelp,
              errorText: showErrors && !action.secretFits
                  ? l10n.hostAutomationSecretInvalid
                  : null,
              onChanged: (secret) => onChanged(() => action.secret = secret),
            ),
          ],
          HostFormAutomationActionKind.campaignHandoff => [
            if (action.messageError case final error?)
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.forms,
                onRetry: () => onMessage(action.campaignId!),
              ),
            CatchChoiceField<String>(
              label: l10n.hostAutomationDraft,
              help: l10n.hostAutomationDraftHelp,
              value: action.campaignId,
              placeholder: messages == null
                  ? l10n.hostAutomationDraftsLoading
                  : messages.error == null &&
                        messages.messages.isEmpty &&
                        !messages.hasMore
                  ? l10n.hostAutomationDraftsEmpty
                  : null,
              error: missing(action.campaignId),
              options: [
                for (final message
                    in messages?.messages ?? const <HostCampaignSendSummary>[])
                  CatchSelectionMenuItem(
                    value: message.campaignId,
                    label:
                        '${message.name} · '
                        '${message.templateName ?? message.name} · '
                        '${message.savedAudienceName ?? l10n.hostSavedAudiencesManage}',
                  ),
                // The one chosen before may be older than the ones read.
                if (action.campaignId case final id?
                    when !(messages?.messages.any((m) => m.campaignId == id) ??
                        false))
                  CatchSelectionMenuItem(
                    value: id,
                    label: l10n.hostAutomationCurrentDraft,
                  ),
              ],
              onChanged: messages == null ? null : (id) => onMessage(id!),
            ),
            // The field hears only another draft, so the same one is read
            // again here after it was edited.
            if (action.campaignId case final id?)
              CatchButton(
                key: ValueKey('automation-draft-latest-${action.id}'),
                label: l10n.hostAutomationDraftLatest,
                variant: CatchButtonVariant.quiet,
                status: action.loadingMessage
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: () => onMessage(id),
              ),
            if (messages?.error case final error?)
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.forms,
                onRetry: onMoreMessages,
              )
            else if (messages != null && messages.hasMore)
              CatchButton(
                label: l10n.hostAutomationDraftsMore,
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                status: messages.loadingMore
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: onMoreMessages,
              ),
          ],
          _ => const <Widget>[],
        },
      ],
    );
  }
}
