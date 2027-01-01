import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/parts/host_choice_card.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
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
    this.queue,
  });

  final HostSendsState state;
  final VoidCallback onConversation;
  final VoidCallback onGroup;
  final VoidCallback onEvent;
  final VoidCallback onFollowers;
  final VoidCallback onSetUpWhatsapp;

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
              HostChoiceCard(
                key: const ValueKey<String>('host-send-intent-saved-audience'),
                title: l10n.hostNewMessageGroup,
                body: switch (state.setupStatus) {
                  HostSendsReadStatus.loading => l10n.hostSendsChannelChecking,
                  HostSendsReadStatus.error => l10n.hostNewMessageUnavailable,
                  HostSendsReadStatus.ready =>
                    groupReady
                        ? l10n.hostNewMessageGroupBody
                        : l10n.hostNewMessageGroupSetup,
                },
                icon: CatchIcons.people,
                onTap: switch (state.setupStatus) {
                  HostSendsReadStatus.loading => null,
                  _ when groupReady => onGroup,
                  _ => onSetUpWhatsapp,
                },
              ),
            HostChoiceCard(
              key: const ValueKey<String>(
                'host-send-intent-event-announcement',
              ),
              title: l10n.hostNewMessageEvent,
              body: switch (announcement.status) {
                HostSendsAnnouncementStatus.checkingEvents ||
                HostSendsAnnouncementStatus.checkingAudience =>
                  l10n.hostSendsChannelChecking,
                HostSendsAnnouncementStatus.unavailable =>
                  l10n.hostNewMessageUnavailable,
                HostSendsAnnouncementStatus.noEvent =>
                  l10n.hostNewMessageEventNone,
                HostSendsAnnouncementStatus.blocked =>
                  l10n.hostNewMessageEventEmpty(
                    event: announcement.event!.title,
                  ),
                HostSendsAnnouncementStatus.ready =>
                  announcement.booked > 0
                      ? l10n.hostNewMessageEventBooked(
                          event: announcement.event!.title,
                          count: announcement.booked,
                        )
                      : l10n.hostNewMessageEventInvited(
                          event: announcement.event!.title,
                          count: announcement.prospective,
                        ),
              },
              icon: CatchIcons.event,
              onTap: announcement.status == HostSendsAnnouncementStatus.ready
                  ? onEvent
                  : null,
            ),
            HostChoiceCard(
              key: const ValueKey<String>('host-send-intent-follower-update'),
              title: l10n.hostNewMessageFollowers,
              body: switch (state.quotaStatus) {
                HostSendsReadStatus.loading => l10n.hostSendsChannelChecking,
                HostSendsReadStatus.error => l10n.hostNewMessageUnavailable,
                HostSendsReadStatus.ready =>
                  quota! > 0
                      ? l10n.hostNewMessageFollowersLeft(count: quota)
                      : switch (state.allowance?.nextUpdateAt) {
                          final next? => l10n.hostNewMessageFollowersNext(
                            time: AppTimeFormatters.monthDayTime(next),
                          ),
                          null => l10n.hostNewMessageFollowersUsed,
                        },
              },
              icon: CatchIcons.announce,
              onTap: (quota ?? 0) > 0 ? onFollowers : null,
            ),
          ],
        ),
        ?queue,
      ],
    );
  }
}
