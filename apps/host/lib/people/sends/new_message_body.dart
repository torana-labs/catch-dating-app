import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/parts/host_choice_card.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// New message: what to send, a card each, with why when one can't start now;
/// then the handoffs still to send by hand ([queue]). A saved group needs
/// WhatsApp, so until that is set up its card opens the setup.
class HostNewMessageBody extends StatelessWidget {
  const HostNewMessageBody({
    super.key,
    required this.state,
    required this.onConversation,
    required this.onGroup,
    required this.onEvent,
    required this.onFollowers,
    required this.onSetUpWhatsapp,
    required this.onNewEvent,
    required this.onRetry,
    this.queue,
  });

  final HostSendsState state;
  final VoidCallback onConversation;
  final VoidCallback onGroup;
  final VoidCallback onEvent;
  final VoidCallback onFollowers;
  final VoidCallback onSetUpWhatsapp;

  /// Makes an event, when none is coming up to message about.
  final VoidCallback onNewEvent;

  /// Reads what could not be checked again.
  final VoidCallback onRetry;

  /// Messages waiting for the host's own send, where no list shows them.
  final Widget? queue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final announcement = state.announcement;
    final quota = state.quota;
    final groupReady = state.setup?.canComposeCampaign ?? false;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        HostChoiceSection(
          question: l10n.hostSendsIntentTitle,
          children: [
            HostChoiceCard(
              key: const ValueKey<String>('host-send-intent-conversation'),
              title: l10n.hostNewMessageReply,
              body: l10n.hostNewMessageReplyBody,
              icon: CatchIcons.conversations,
              onTap: onConversation,
            ),
            if (state.showWhatsappSetup)
              switch (state.setupStatus) {
                HostSendsReadStatus.loading => const CatchSection.loading(
                  rows: 1,
                ),
                HostSendsReadStatus.error => CatchSection.failed(
                  key: const ValueKey<String>('host-send-setup-failed'),
                  message: l10n.loadFailedWhatsappSetup,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: onRetry,
                ),
                HostSendsReadStatus.ready => HostChoiceCard(
                  key: const ValueKey<String>(
                    'host-send-intent-saved-audience',
                  ),
                  title: l10n.hostNewMessageGroup,
                  body: groupReady
                      ? l10n.hostNewMessageGroupBody
                      : l10n.hostNewMessageGroupSetup,
                  icon: CatchIcons.people,
                  onTap: groupReady ? onGroup : onSetUpWhatsapp,
                ),
              },
            switch (announcement.status) {
              HostSendsAnnouncementStatus.checkingEvents ||
              HostSendsAnnouncementStatus.checkingAudience =>
                const CatchSection.loading(rows: 1),
              HostSendsAnnouncementStatus.unavailable => CatchSection.failed(
                key: const ValueKey<String>('host-send-events-failed'),
                message: l10n.hostPeopleComposeErrorTitle,
                retryLabel: l10n.sharedActionTryAgain,
                onRetry: onRetry,
              ),
              HostSendsAnnouncementStatus.noEvent => CatchSection(
                key: const ValueKey<String>('host-send-no-event'),
                whenEmpty: CatchEmptyReason.needsFirst(
                  title: l10n.emptyFormSettingsEventTitle,
                  action: CatchEmptyAction(
                    key: const ValueKey<String>('host-send-new-event'),
                    label: l10n.hostEventsNew,
                    onPressed: onNewEvent,
                  ),
                ),
                children: const [],
              ),
              HostSendsAnnouncementStatus.blocked => HostChoiceCard(
                key: const ValueKey<String>(
                  'host-send-intent-event-announcement',
                ),
                title: l10n.hostNewMessageEvent,
                body: l10n.hostNewMessageEventEmpty(
                  event: announcement.event!.title,
                ),
                icon: CatchIcons.event,
                onTap: null,
              ),
              HostSendsAnnouncementStatus.ready => HostChoiceCard(
                key: const ValueKey<String>(
                  'host-send-intent-event-announcement',
                ),
                title: l10n.hostNewMessageEvent,
                body: announcement.booked > 0
                    ? l10n.hostNewMessageEventBooked(
                        event: announcement.event!.title,
                        count: announcement.booked,
                      )
                    : l10n.hostNewMessageEventInvited(
                        event: announcement.event!.title,
                        count: announcement.prospective,
                      ),
                icon: CatchIcons.event,
                onTap: onEvent,
              ),
            },
            switch (state.quotaStatus) {
              HostSendsReadStatus.loading => const CatchSection.loading(
                rows: 1,
              ),
              HostSendsReadStatus.error => CatchSection.failed(
                key: const ValueKey<String>('host-send-quota-failed'),
                message: l10n.loadFailedFollowerUpdates,
                retryLabel: l10n.sharedActionTryAgain,
                onRetry: onRetry,
              ),
              HostSendsReadStatus.ready => HostChoiceCard(
                key: const ValueKey<String>('host-send-intent-follower-update'),
                title: l10n.hostNewMessageFollowers,
                body: quota! > 0
                    ? l10n.hostNewMessageFollowersLeft(count: quota)
                    : l10n.hostNewMessageFollowersUsed,
                icon: CatchIcons.announce,
                onTap: quota > 0 ? onFollowers : null,
              ),
            },
          ],
        ),
        ?queue,
      ],
    );
  }
}
