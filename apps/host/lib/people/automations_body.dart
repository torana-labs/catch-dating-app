import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/events/event_defaults_pending_notice.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Why these switches name no field of a data contract.
const _exemption = 'Automatic message on or off.';

/// Automatic messages: what goes out around each event, starting with the
/// two built-in messages; the rules that keep people coming; Add an automatic
/// message; and the WhatsApp number they go out from.
class HostAutomationsBody extends StatelessWidget {
  const HostAutomationsBody({
    super.key,
    required this.state,
    required this.onWhatsapp,
    required this.onSwitch,
    required this.onAdd,
    required this.onRetry,
    this.eventMessages = const HostEventMessagesHidden(),
    this.onEventMessages,
    this.onRetryUpdate,
    this.saveError,
    this.saving = false,
    this.sending,
    this.changing = const {},
    this.failed = const {},
  });

  final HostAutomationsState state;

  /// The reminder and the thanks, for someone who may change events.
  final HostEventMessages eventMessages;

  /// Saves the event defaults with a switch changed.
  final void Function(ManagerEventSetupPreferences next)? onEventMessages;

  /// Sends an unconfirmed defaults save again; null while there is none.
  final VoidCallback? onRetryUpdate;

  /// Why the last defaults save did not go through.
  final Object? saveError;

  /// A defaults save is on its way.
  final bool saving;

  /// The messages as that save sets them, when it was started here.
  final EventAutoMessages? sending;

  /// Opens the WhatsApp setup, which connects or disconnects the sender.
  final VoidCallback onWhatsapp;
  final void Function(HostFormAutomationRule rule, bool enabled) onSwitch;
  final VoidCallback onAdd;
  final VoidCallback onRetry;

  /// What the rules with a change on its way are switched to.
  final Map<String, bool> changing;

  /// Why a rule's last change did not go through, by the rule's id.
  final Map<String, Object> failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // A save started here shows in its switch; one from an earlier visit in the
    // notice that sends it again.
    final retry = sending == null ? onRetryUpdate : null;
    final save = retry != null ? null : onEventMessages;
    final error = saving ? null : saveError;
    return CatchDataBody<HostAutomationsState>(
      data: switch ((state.status, eventMessages)) {
        (HostAutomationsStatus.error, _) ||
        (_, HostEventMessagesFailed()) => CatchData.failed(
          CatchErrorState(
            title: l10n.hostPeopleAutomationsErrorTitle,
            message: l10n.hostPeopleAutomationsErrorBody,
            retryLabel: l10n.hostPeopleRetry,
            onRetry: onRetry,
          ),
        ),
        (HostAutomationsStatus.loading, _) ||
        (_, HostEventMessagesLoading()) => const CatchData.loading(),
        (HostAutomationsStatus.ready, _) => CatchData.ready(state),
      },
      sample: hostAutomationsSample,
      sectionsBuilder: (state) => [
        if (retry != null)
          HostEventDefaultsPendingNotice(
            key: const ValueKey<String>('host-automations-unresolved'),
            onRetry: saving ? null : retry,
            // The notice already says that it may have gone through.
            error: error == null || isUnconfirmedWrite(error) ? null : error,
          )
        else if (error != null)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.organizer),
        CatchSection(
          title: l10n.hostPeopleAutomationsAroundTitle,
          empty: l10n.hostPeopleAutomationsEmpty,
          children: [
            if (eventMessages case final HostEventMessagesReady messages) ...[
              CatchSettingRow(
                key: const ValueKey<String>('host-automations-reminder'),
                title: l10n.hostEventSettingsArrival,
                support: l10n.hostEventSettingsArrivalBody,
                contractExemption: _exemption,
                value: sending?.arrival ?? messages.reminder,
                onChanged: save == null
                    ? null
                    : (on) => save(messages.withMessages(reminder: on)),
              ),
              CatchSettingRow(
                key: const ValueKey<String>('host-automations-thanks'),
                title: l10n.hostEventSettingsThankYou,
                support: l10n.hostEventSettingsThankYouBody,
                contractExemption: _exemption,
                value: sending?.thankYou ?? messages.thanks,
                onChanged: save == null
                    ? null
                    : (on) => save(messages.withMessages(thanks: on)),
              ),
            ],
            for (final rule in state.aroundEvents) ...[
              if (failed[rule.ruleId] case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.organizer,
                ),
              HostAutomationRuleRow(
                rule: rule,
                changing: changing[rule.ruleId],
                onSwitch: onSwitch,
              ),
            ],
          ],
        ),
        CatchSection(
          title: l10n.hostPeopleAutomationsKeepingTitle,
          children: [
            // Each message says when it goes. Only an empty list needs telling,
            // and the way to fill it is its one row.
            if (state.keepingPeople.isEmpty)
              CatchLinkRow(
                title: l10n.hostPeopleAutomationsAdd,
                support: l10n.hostPeopleAutomationsKeepingKicker,
                onTap: onAdd,
              ),
            for (final rule in state.keepingPeople) ...[
              if (failed[rule.ruleId] case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.organizer,
                ),
              HostAutomationRuleRow(
                rule: rule,
                // The heading already says it.
                saysWhen:
                    rule.trigger != HostFormAutomationTrigger.responseSubmitted,
                changing: changing[rule.ruleId],
                onSwitch: onSwitch,
              ),
            ],
          ],
        ),
        if (state.keepingPeople.isNotEmpty)
          CatchButton(
            label: l10n.hostPeopleAutomationsAdd,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.add, size: CatchIconSize.md),
            fullWidth: true,
            onPressed: onAdd,
          ),
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('host-automations-whatsapp'),
              title: l10n.hostPeopleAutomationsWhatsapp,
              support: _whatsappNote(context, state),
              value: switch (state.whatsappOn) {
                true => l10n.hostOrganizerPaymentAccountConnected,
                false => l10n.hostOrganizerPaymentAccountNotConnected,
                null => null,
              },
              onTap: onWhatsapp,
            ),
          ],
        ),
      ],
    );
  }

  /// What it costs before a number is connected; how much it sent after.
  String? _whatsappNote(BuildContext context, HostAutomationsState state) {
    final l10n = context.l10n;
    if (state.whatsappOn == false) {
      return l10n.hostPeopleAutomationsWhatsappNote;
    }
    if (state.sentThisMonth == 0) return null;
    final sent = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(state.sentThisMonth);
    return l10n.hostPeopleAutomationsSentCount(
      count: state.sentMore ? l10n.hostPeopleCountAtLeast(count: sent) : sent,
    );
  }
}

/// One of the organizer's own rules with its switch.
class HostAutomationRuleRow extends StatelessWidget {
  const HostAutomationRuleRow({
    super.key,
    required this.rule,
    required this.changing,
    required this.onSwitch,
    this.saysWhen = true,
  });

  final HostFormAutomationRule rule;

  /// Whether the row says when its message goes.
  final bool saysWhen;

  /// What a change on its way switches it to.
  final bool? changing;
  final void Function(HostFormAutomationRule rule, bool enabled) onSwitch;

  @override
  Widget build(BuildContext context) => CatchSettingRow(
    key: ValueKey<String>('host-automation-${rule.ruleId}'),
    title: rule.name,
    support: saysWhen
        ? hostAutomationTrigger(context.l10n, rule.trigger)
        : null,
    contractExemption: _exemption,
    value: changing ?? rule.enabled,
    onChanged: (enabled) => onSwitch(rule, enabled),
  );
}

/// When a rule runs, in the host's words.
String hostAutomationTrigger(
  AppLocalizations l10n,
  HostFormAutomationTrigger trigger,
) => switch (trigger) {
  HostFormAutomationTrigger.eventAttended =>
    l10n.hostPeopleAutomationsWhenAttended,
  HostFormAutomationTrigger.applicationAccepted =>
    l10n.hostPeopleAutomationsWhenAccepted,
  HostFormAutomationTrigger.responseSubmitted =>
    l10n.hostPeopleAutomationsWhenAnswered,
  HostFormAutomationTrigger.responseWithdrawn =>
    l10n.hostPeopleAutomationsWhenWithdrawn,
  HostFormAutomationTrigger.answerMatches =>
    l10n.hostPeopleAutomationsWhenMatches,
};
