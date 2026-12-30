import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/events/event_defaults_pending_notice.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/parts/messaging_switch_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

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
    this.saving = false,
    this.changing = const <String>{},
  });

  final HostAutomationsState state;

  /// The reminder and the thanks, for someone who may change events.
  final HostEventMessages eventMessages;

  /// Saves the event defaults with a switch changed.
  final void Function(ManagerEventSetupPreferences next)? onEventMessages;

  /// Sends an unconfirmed defaults save again; null while there is none.
  final VoidCallback? onRetryUpdate;

  /// A defaults save is on its way.
  final bool saving;

  /// Opens the WhatsApp setup, which connects or disconnects the sender.
  final VoidCallback onWhatsapp;
  final void Function(HostFormAutomationRule rule, bool enabled) onSwitch;
  final VoidCallback onAdd;
  final VoidCallback onRetry;

  /// Rules with an on or off change on its way.
  final Set<String> changing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.status == HostAutomationsStatus.error ||
        eventMessages is HostEventMessagesFailed) {
      return CatchPageBody.screen(
        child: CatchLocalizedErrorState(
          state.error ?? StateError('The automations could not be read'),
          title: l10n.loadFailedYourAutomations,
          context: AppErrorContext.organizer,
          onRetry: onRetry,
        ),
      );
    }
    if (state.status == HostAutomationsStatus.loading ||
        eventMessages is HostEventMessagesLoading) {
      return const CatchPageBody.screen(
        child: CatchSkeleton.page(CatchSkeletonBlock.rows),
      );
    }
    final save = saving || onRetryUpdate != null ? null : onEventMessages;
    return CatchPageBody.screen(
      child: CatchSectionList(
        emptyStateOmitted: true,
        children: [
          if (onRetryUpdate case final retry?)
            HostEventDefaultsPendingNotice(
              key: const ValueKey<String>('host-automations-unresolved'),
              onRetry: saving ? null : retry,
            ),
          CatchSection(
            title: l10n.hostPeopleAutomationsAroundTitle,
            whenEmpty: CatchEmptyReason.fillsItself(
              title: l10n.emptyAutomationsAroundEachEventTitle,
            ),
            children: [
              if (eventMessages case final HostEventMessagesReady messages) ...[
                MessagingSwitchRow(
                  key: const ValueKey<String>('host-automations-reminder'),
                  title: l10n.hostEventSettingsArrival,
                  note: l10n.hostEventSettingsArrivalBody,
                  value: messages.reminder,
                  onChanged: save == null
                      ? null
                      : (on) => save(messages.withMessages(reminder: on)),
                ),
                MessagingSwitchRow(
                  key: const ValueKey<String>('host-automations-thanks'),
                  title: l10n.hostEventSettingsThankYou,
                  note: l10n.hostEventSettingsThankYouBody,
                  value: messages.thanks,
                  onChanged: save == null
                      ? null
                      : (on) => save(messages.withMessages(thanks: on)),
                ),
              ],
              for (final rule in state.aroundEvents)
                HostAutomationRuleRow(
                  rule: rule,
                  changing: changing.contains(rule.ruleId),
                  onSwitch: onSwitch,
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostPeopleAutomationsKeepingTitle,
            note: l10n.hostPeopleAutomationsKeepingKicker,
            whenEmpty: CatchEmptyReason.fillsItself(
              title: l10n.emptyAutomationsAroundEachEventTitle,
            ),
            children: [
              for (final rule in state.keepingPeople)
                HostAutomationRuleRow(
                  rule: rule,
                  changing: changing.contains(rule.ruleId),
                  onSwitch: onSwitch,
                ),
            ],
          ),
          CatchButton(
            label: l10n.hostPeopleAutomationsAdd,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.add, size: CatchIconSize.md),
            fullWidth: true,
            onPressed: onAdd,
          ),
          CatchSection(
            title: l10n.hostPeopleAutomationsWhatsappSection,
            children: [
              CatchIndexRow(
                key: const ValueKey<String>('host-automations-whatsapp'),
                title: l10n.hostPeopleAutomationsWhatsapp,
                subtitle: _whatsappNote(context),
                onTap: onWhatsapp,
                end: switch (state.whatsappOn) {
                  true => CatchRowEnd.value(
                    l10n.hostOrganizerPaymentAccountConnected,
                  ),
                  false => CatchRowEnd.value(
                    l10n.hostOrganizerPaymentAccountNotConnected,
                  ),
                  null => const CatchRowEnd.opens(),
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// What it costs before a number is connected; how much it sent after.
  String? _whatsappNote(BuildContext context) {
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
  });

  final HostFormAutomationRule rule;
  final bool changing;
  final void Function(HostFormAutomationRule rule, bool enabled) onSwitch;

  @override
  Widget build(BuildContext context) => MessagingSwitchRow(
    key: ValueKey<String>('host-automation-${rule.ruleId}'),
    title: rule.name,
    note: hostAutomationTrigger(context.l10n, rule.trigger),
    value: rule.enabled,
    onChanged: changing ? null : (enabled) => onSwitch(rule, enabled),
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
