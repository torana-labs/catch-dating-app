import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:flutter/foundation.dart';

/// The ids of group threads start with this, so one `threadId` in a link
/// names either a person or a group.
const hostGroupThreadPrefix = 'group:';

/// Whether [threadId] names a group thread.
bool isHostGroupThread(String? threadId) =>
    threadId?.startsWith(hostGroupThreadPrefix) ?? false;

/// Who a group thread goes to. A [campaign] is an older WhatsApp campaign
/// that names no saved audience, so it stands alone.
enum HostGroupAudience {
  guests,
  waitlist,
  everyone,
  savedAudience,
  followers,
  campaign,
}

enum HostGroupMessageKind { announcement, update, campaign }

/// One message to a whole audience, with only the facts a read holds.
@immutable
class HostGroupMessage {
  const HostGroupMessage({
    required this.id,
    required this.kind,
    required this.at,
    this.text,
    this.name,
    this.people,
    this.delivered,
    this.read,
    this.needsAttention = false,
    this.draft = false,
  });

  /// The broadcast, post or campaign id.
  final String id;
  final HostGroupMessageKind kind;
  final DateTime at;

  /// The words that went out; null when the app cannot read them.
  final String? text;

  /// A campaign's name.
  final String? name;

  /// How many people it went to; null when not known.
  final int? people;

  /// How many it reached and how many read it; null when not tracked.
  final int? delivered;
  final int? read;

  /// Some deliveries failed.
  final bool needsAttention;

  /// A campaign that has not gone out.
  final bool draft;
}

/// Everything sent to one audience, oldest first.
@immutable
class HostGroupThread {
  const HostGroupThread({
    required this.id,
    required this.audience,
    required this.name,
    required this.messages,
    this.eventId,
    this.savedAudienceId,
    this.tonight = false,
    this.canWrite = true,
  });

  /// The audience [id] names, before anything was sent to it: enough to write
  /// the first message. Null for a campaign, which has nobody to write to
  /// again, and for an id the app does not know.
  static HostGroupThread? unsent(String id) {
    if (!id.startsWith(hostGroupThreadPrefix)) return null;
    switch (id.substring(hostGroupThreadPrefix.length).split(':')) {
      case ['event', final eventId, final audience]:
        final known = HostGroupAudience.values.asNameMap()[audience];
        return known == null
            ? null
            : HostGroupThread(
                id: id,
                audience: known,
                name: '',
                messages: const [],
                eventId: eventId,
              );
      case ['audience', final audienceId]:
        return HostGroupThread(
          id: id,
          audience: HostGroupAudience.savedAudience,
          name: '',
          messages: const [],
          savedAudienceId: audienceId,
        );
      case ['followers']:
        return HostGroupThread(
          id: id,
          audience: HostGroupAudience.followers,
          name: '',
          messages: const [],
        );
      default:
        return null;
    }
  }

  final String id;
  final HostGroupAudience audience;

  /// The event's, saved audience's or campaign's name; empty for followers.
  final String name;

  /// Oldest first; empty only for an [unsent] thread.
  final List<HostGroupMessage> messages;
  final String? eventId;
  final String? savedAudienceId;

  /// Its event is today.
  final bool tonight;

  /// A new message can start here: not once the event is over.
  final bool canWrite;

  HostGroupMessage get latest => messages.last;

  /// Whether the filters leave this thread in the list. A group never waits
  /// on the host, so Unread hides them all.
  bool matches({
    required HostMessagesFilter filter,
    required HostInboxScope? scope,
    required HostInboxAudienceSegment segment,
  }) {
    final shown = switch (filter) {
      HostMessagesFilter.all => true,
      HostMessagesFilter.unread => false,
      HostMessagesFilter.tonight => tonight,
    };
    if (!shown) return false;
    if (scope == null) return true;
    if (scope.eventId == null || scope.eventId != eventId) return false;
    return switch (audience) {
      HostGroupAudience.guests => segment == HostInboxAudienceSegment.booked,
      HostGroupAudience.waitlist =>
        segment == HostInboxAudienceSegment.prospective,
      _ => true,
    };
  }

  /// The compose form's audience for an event thread.
  HostComposeAudience? get composeAudience => switch (audience) {
    HostGroupAudience.guests => HostComposeAudience.booked,
    HostGroupAudience.waitlist => HostComposeAudience.waitlist,
    HostGroupAudience.everyone => HostComposeAudience.everyone,
    _ => null,
  };
}

/// The group threads the loaded sends make, and what may be missing.
@immutable
class HostGroupThreads {
  const HostGroupThreads({
    this.threads = const <HostGroupThread>[],
    this.loading = false,
    this.failed = false,
    this.error,
    this.more = HostMessagesMore.none,
  });

  /// Newest first.
  final List<HostGroupThread> threads;
  final bool loading;
  final bool failed;

  /// Why the sends could not be read, when they [failed].
  final Object? error;
  final HostMessagesMore more;
}

/// One thread per audience from the send history: an event's guests, its
/// waitlist, or both; a saved audience; the followers. [postTexts] holds the
/// words of follower updates. A cancelled campaign never went out and is
/// left out.
List<HostGroupThread> composeHostGroupThreads({
  required List<HostSendSummary> sends,
  required Map<String, String> postTexts,
  required List<Event> events,
  required DateTime now,
}) {
  final eventsById = {for (final event in events) event.id: event};
  final byId = <String, List<HostSendSummary>>{};
  for (final send in sends) {
    if (send is HostCampaignSendSummary && send.status == 'cancelled') continue;
    byId.putIfAbsent(_threadId(send), () => []).add(send);
  }
  final threads = <HostGroupThread>[];
  for (final MapEntry(key: id, value: group) in byId.entries) {
    final messages = [for (final send in group) _message(send, postTexts)]
      ..sort((a, b) => a.at.compareTo(b.at));
    threads.add(switch (group.first) {
      HostAnnouncementSendSummary(
        :final eventId,
        :final eventName,
        :final audience,
      ) =>
        HostGroupThread(
          id: id,
          audience: _eventAudience(audience),
          name: eventName,
          messages: messages,
          eventId: eventId,
          tonight: switch (eventsById[eventId]) {
            final event? =>
              !event.isCancelled && _sameDay(event.startTime, now),
            null => false,
          },
          canWrite: switch (eventsById[eventId]) {
            final event? => !event.isCancelled && event.endTime.isAfter(now),
            null => false,
          },
        ),
      HostCampaignSendSummary(
        :final savedAudienceId?,
        :final savedAudienceName,
        :final name,
      ) =>
        HostGroupThread(
          id: id,
          audience: HostGroupAudience.savedAudience,
          name: savedAudienceName ?? name,
          messages: messages,
          savedAudienceId: savedAudienceId,
        ),
      HostCampaignSendSummary(:final name) => HostGroupThread(
        id: id,
        audience: HostGroupAudience.campaign,
        name: name,
        messages: messages,
        canWrite: false,
      ),
      HostFollowerUpdateSendSummary() => HostGroupThread(
        id: id,
        audience: HostGroupAudience.followers,
        name: '',
        messages: messages,
      ),
    });
  }
  threads.sort((a, b) => b.latest.at.compareTo(a.latest.at));
  return List.unmodifiable(threads);
}

HostGroupAudience _eventAudience(String audience) => switch (audience) {
  'booked' => HostGroupAudience.guests,
  'prospective' => HostGroupAudience.waitlist,
  _ => HostGroupAudience.everyone,
};

String _threadId(HostSendSummary send) {
  final key = switch (send) {
    HostAnnouncementSendSummary(:final eventId, :final audience) =>
      'event:$eventId:${_eventAudience(audience).name}',
    HostCampaignSendSummary(:final savedAudienceId?) =>
      'audience:$savedAudienceId',
    HostCampaignSendSummary(:final campaignId) => 'campaign:$campaignId',
    HostFollowerUpdateSendSummary() => 'followers',
  };
  return '$hostGroupThreadPrefix$key';
}

HostGroupMessage _message(
  HostSendSummary send,
  Map<String, String> postTexts,
) => switch (send) {
  HostAnnouncementSendSummary() => HostGroupMessage(
    id: send.broadcastId,
    kind: HostGroupMessageKind.announcement,
    at: send.sentAt,
    people: send.recipientCount,
    needsAttention: send.partialFailure,
  ),
  HostFollowerUpdateSendSummary() => HostGroupMessage(
    id: send.postId,
    kind: HostGroupMessageKind.update,
    at: send.createdAt,
    text: postTexts[send.postId],
    people: send.hasTrackedDelivery ? send.recipientCount : null,
    delivered: send.hasTrackedDelivery ? send.activityAvailableCount : null,
    needsAttention: send.deliveryStatus == 'partial',
  ),
  HostCampaignSendSummary() => _campaign(send),
};

/// A campaign counts each person once, in their latest state, so someone who
/// read it is no longer in `delivered`.
HostGroupMessage _campaign(HostCampaignSendSummary send) {
  final HostCampaignCounts counts = send.deliveryCounts;
  final dispatchedAt = send.dispatchedAt;
  final read = counts['read'] + counts['replied'];
  return HostGroupMessage(
    id: send.campaignId,
    kind: HostGroupMessageKind.campaign,
    at: dispatchedAt ?? send.activityAt,
    name: send.name,
    people: send.audienceCounts['total'],
    delivered: dispatchedAt == null ? null : counts['delivered'] + read,
    read: dispatchedAt == null ? null : read,
    needsAttention: send.status == 'partiallyFailed',
    draft: dispatchedAt == null,
  );
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
