import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_host_app/people/group_thread_body.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_groups_controller.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_platform/routing/route_contract.dart';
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
  });

  final String organizerId;

  /// The group's id, from [HostGroupThread.id].
  final String threadId;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) => HostGroupThreadBody(
    key: const ValueKey<String>('host-group-thread'),
    threads: ref.watch(hostGroupThreadsProvider(organizerId)),
    threadId: threadId,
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
