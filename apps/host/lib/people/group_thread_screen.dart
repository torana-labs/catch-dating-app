import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_host_app/people/conversation/conversation_body.dart';
import 'package:catch_host_app/people/group_thread_body.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_groups_controller.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A group thread, as a pane beside Messages or the whole phone screen. It
/// watches [hostGroupThreadsProvider]; writing opens the form that already
/// sends to that audience.
class HostGroupThreadScreen extends ConsumerWidget {
  const HostGroupThreadScreen({
    super.key,
    required this.organizerId,
    required this.threadId,
    required this.onBack,
    this.presentation = HostConversationPresentation.screen,
  });

  final String organizerId;

  /// The group's id, from [HostGroupThread.id].
  final String threadId;
  final VoidCallback onBack;

  /// Its own screen with a top bar on a phone, or a pane beside Messages.
  final HostConversationPresentation presentation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threads = ref.watch(hostGroupThreadsProvider(organizerId));
    final body = HostGroupThreadBody(
      key: const ValueKey<String>('host-group-thread'),
      threads: threads,
      threadId: threadId,
      presentation: presentation,
      onBack: onBack,
      onWrite: (thread) => _write(context, thread),
      onCampaign: (campaignId) => context.pushNamed(
        Routes.hostInboxScreen.name,
        queryParameters: {
          'organizerId': organizerId,
          'workspace': 'campaigns',
          'campaignId': campaignId,
        },
      ),
      onMore: () =>
          ref.read(hostSendPagesProvider(organizerId).notifier).loadMore(),
      onRetry: () => ref.invalidate(hostSendPagesProvider(organizerId)),
    );
    if (presentation == HostConversationPresentation.pane) return body;
    final l10n = context.l10n;
    final thread = threads.threads
        .where((thread) => thread.id == threadId)
        .firstOrNull;
    return CatchScreen.fixed(
      key: const ValueKey<String>('host-messages-screen'),
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: thread == null
            ? l10n.hostPeopleViewMessages
            : hostGroupThreadTitle(l10n, thread),
        kicker: thread == null ? null : hostGroupThreadSize(l10n, thread),
        back: CatchTopBarBack(label: l10n.hostPeopleBack, onPressed: onBack),
      ),
      body: body,
    );
  }

  void _write(BuildContext context, HostGroupThread thread) {
    if (thread.eventId case final eventId?) {
      context.pushNamed(
        Routes.hostNewMessageScreen.name,
        queryParameters: {
          'organizerId': organizerId,
          'eventId': eventId,
          'audience': ?thread.composeAudience?.name,
        },
      );
    } else if (thread.savedAudienceId case final audienceId?) {
      context.pushNamed(
        Routes.hostInboxScreen.name,
        queryParameters: {
          'organizerId': organizerId,
          'workspace': 'campaigns',
          'compose': '1',
          'audienceId': audienceId,
        },
      );
    } else {
      // A follower update starts from the chooser, which knows how many are
      // left this week.
      openHostSendChooser(context, organizerId);
    }
  }
}
