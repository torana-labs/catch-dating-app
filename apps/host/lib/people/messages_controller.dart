import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_participation_roster.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_forms/data/read_models/host_form_automation_reads.dart';
import 'package:catch_host_app/people/conversation/conversation_pages_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_program_controller.dart';
import 'package:catch_host_app/people/messages_groups_controller.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/public_profiles_lookup.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'messages_controller.g.dart';

/// Which conversations Messages shows: the filter, the scope and segment,
/// the name search, and the day Tonight means.
@immutable
class HostMessagesRequest {
  const HostMessagesRequest({
    required this.organizerId,
    required this.day,
    this.filter = HostMessagesFilter.all,
    this.scope,
    this.segment = HostInboxAudienceSegment.booked,
    this.query = '',
  });

  final String organizerId;

  /// Today, at midnight.
  final DateTime day;
  final HostMessagesFilter filter;

  /// Null lists every conversation.
  final HostInboxScope? scope;
  final HostInboxAudienceSegment segment;
  final String query;

  @override
  bool operator ==(Object other) =>
      other is HostMessagesRequest &&
      other.organizerId == organizerId &&
      other.day == day &&
      other.filter == filter &&
      other.scope == scope &&
      other.segment == segment &&
      other.query == query;

  @override
  int get hashCode =>
      Object.hash(organizerId, day, filter, scope, segment, query);
}

// provider-graph: high-fan-out:hostMessagesControllerProvider accepted -- One route read model for the Messages list: the account, the live Catch conversations and their older pages, the WhatsApp thread pages, the group threads made from the send history, the organizer's events and programs for the filter's Event group, the chosen event's bookings for Booked and Prospective and a program's verified identity. Each source answers one visible part of the same list, and splitting them would let the scope, counts and partial notice disagree.
/// Messages, composed from the Catch conversations listener and its older
/// pages, the WhatsApp threads listener and its pages, the group threads
/// of the send history, the organizer's
/// events (for Tonight and the filter's Event group), their programs and the
/// chosen event's bookings (for Booked and Prospective). A program scope reads only that program's verified
/// identity: no source carries per-message program provenance.
@riverpod
HostMessagesState hostMessagesController(Ref ref, HostMessagesRequest request) {
  final organizerId = request.organizerId;
  final scope = request.scope;
  final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
  final live = catchAsyncStateFromAsyncValue(
    ref.watch(chatsListViewModelProvider),
  );
  final catchRead = catchAsyncStateFromAsyncValue(
    ref.watch(hostInboxCatchViewModelProvider),
  );
  final whatsappRead = catchAsyncStateFromAsyncValue(
    ref.watch(hostWhatsappThreadPagesProvider(organizerId)),
  );
  final eventsRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventsForOrganizerProvider(organizerId)),
  );
  final events = eventsRead.value;
  final programs =
      catchAsyncStateFromAsyncValue(
        ref.watch(organizerProgramListProvider(organizerId)),
      ).value ??
      const <OrganizerProgramSummary>[];
  final scopes = HostMessagesScopes(
    events: orderHostInboxEvents(
      events ?? const <Event>[],
      now: ref.read(appClockProvider).now(),
    ),
    programs: programs,
  );

  if (scope?.programId case final programId?) {
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(hostInboxProgramProvider(organizerId, programId)),
    );
    final program = read.value;
    return HostMessagesState(
      status: HostMessagesStatus.ready,
      filter: request.filter,
      scope: scope,
      query: request.query,
      scopes: HostMessagesScopes(
        events: scopes.events,
        programs: [
          ...programs,
          if (program != null &&
              !programs.any((p) => p.programId == program.programId))
            program,
        ],
      ),
      program: HostMessagesProgram(
        title: program?.title,
        loading: program == null && !read.hasError,
        error: read.hasError || read.hasStaleError ? read.error : null,
      ),
    );
  }

  final catchView = catchRead.value;
  final whatsappPages = whatsappRead.value;
  if (catchView == null || whatsappPages == null) {
    final error = catchRead.hasError ? catchRead.error : whatsappRead.error;
    final failed =
        (catchRead.hasError && catchView == null) ||
        (whatsappRead.hasError && whatsappPages == null);
    return HostMessagesState(
      status: failed ? HostMessagesStatus.error : HostMessagesStatus.loading,
      filter: request.filter,
      scope: scope,
      segment: request.segment,
      query: request.query,
      scopes: scopes,
      error: failed ? error : null,
    );
  }
  final groups = ref.watch(hostGroupThreadsProvider(organizerId));
  final eventId = scope?.eventId;
  final participations = eventId == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(watchEventParticipationsForEventProvider(eventId)),
        ).value;
  final booked = participations == null
      ? null
      : EventParticipationRoster.fromParticipations(
          participations.where((p) => p.eventId == eventId).toList(),
        ).bookedIds.toSet();
  final tonight = <String>{
    for (final event in events ?? const <Event>[])
      if (!event.isCancelled && _sameDay(event.startTime, request.day))
        event.id,
  };
  final inScope = composeHostMessageThreads(
    organizerId: organizerId,
    catchThreads: [...catchView.newMatches, ...catchView.conversations],
    whatsappThreads: whatsappPages.items,
    tonightEventIds: tonight,
    includeSource: switch (scope?.kind) {
      null => null,
      HostInboxScopeKind.general => (eventIds) => eventIds.isEmpty,
      _ => (eventIds) => eventIds.contains(eventId),
    },
    bookedUids: eventId == null ? null : booked,
  );
  final catchPages = uid == null
      ? null
      : ref.watch(hostInboxCatchPagesProvider(uid));
  final catchHasMore =
      catchPages?.canLoadMore(live.value?.sourceWindowMayHaveMore ?? true) ??
      false;
  final sourceFailed =
      live.hasError || catchRead.hasError || whatsappRead.hasError;
  final sourceLoading =
      live.isLoading || catchRead.isLoading || whatsappRead.isLoading;
  final partial =
      sourceFailed ||
      sourceLoading ||
      catchHasMore ||
      catchPages?.error != null ||
      whatsappPages.hasMore;
  // Tonight is told by the events, so without them nobody is ruled out.
  final needsEvents =
      request.filter == HostMessagesFilter.tonight && events == null;
  final query = request.query.trim().toLowerCase();
  final visible = [
    for (final thread in inScope)
      if (switch (request.filter) {
            HostMessagesFilter.all => true,
            HostMessagesFilter.unread => thread.unread,
            HostMessagesFilter.tonight => thread.tonight,
          } &&
          (eventId == null ||
              thread.booked == null ||
              thread.booked ==
                  (request.segment == HostInboxAudienceSegment.booked)) &&
          (query.isEmpty || thread.name.toLowerCase().contains(query)))
        thread,
  ];
  final visibleGroups = [
    for (final group in groups.threads)
      if (group.matches(
            filter: request.filter,
            scope: scope,
            segment: request.segment,
          ) &&
          (query.isEmpty || group.name.toLowerCase().contains(query)))
        group,
  ];
  // The Booked and Prospective counts are people, so sends never hold them
  // back.
  final complete = !partial && (eventId == null || participations != null);
  return HostMessagesState(
    status: HostMessagesStatus.ready,
    filter: request.filter,
    scope: scope,
    segment: request.segment,
    query: request.query,
    scopes: scopes,
    threads: List.unmodifiable(visible),
    groups: List.unmodifiable(visibleGroups),
    unreadCount: inScope.where((thread) => thread.unread).length,
    bookedCount: complete && eventId != null
        ? inScope.where((thread) => thread.booked == true).length
        : null,
    prospectiveCount: complete && eventId != null
        ? inScope.where((thread) => thread.booked == false).length
        : null,
    unclassifiedCount: eventId == null
        ? 0
        : inScope.where((thread) => thread.booked == null).length,
    partial: partial || groups.loading || groups.failed || needsEvents,
    partialFailed:
        sourceFailed || groups.failed || (needsEvents && eventsRead.hasError),
    partialLoading:
        sourceLoading ||
        groups.loading ||
        (needsEvents && !eventsRead.hasError),
    moreSends: groups.more,
    moreCatch: !catchHasMore
        ? HostMessagesMore.none
        : catchPages!.loadingMore
        ? HostMessagesMore.loading
        : catchPages.error != null
        ? HostMessagesMore.failed
        : HostMessagesMore.more,
    moreWhatsapp: !whatsappPages.hasMore
        ? HostMessagesMore.none
        : whatsappPages.loadingMore
        ? HostMessagesMore.loading
        : whatsappPages.nextPageError != null
        ? HostMessagesMore.failed
        : HostMessagesMore.more,
  );
}

/// One row per person: their Catch conversations with this organizer and
/// their WhatsApp threads, keyed the way the inbox opens them. The newest
/// message wins the preview; a person waits on the host when a Catch
/// conversation has unread messages or their newest WhatsApp message is
/// theirs.
List<HostMessageThread> composeHostMessageThreads({
  required String organizerId,
  required List<ChatThreadPreview> catchThreads,
  required List<HostWhatsappThreadSummary> whatsappThreads,
  required Set<String> tonightEventIds,
  bool Function(List<String> eventIds)? includeSource,
  Set<String>? bookedUids,
}) {
  final byPerson = <String, _HostThreadBuilder>{};
  for (final thread in catchThreads) {
    final match = thread.match;
    if (match.organizerId != organizerId ||
        !match.isOrganizerHostInquiry ||
        match.isBlocked ||
        match.isClosed ||
        !(includeSource?.call(thread.eventIds) ?? true)) {
      continue;
    }
    byPerson
        .putIfAbsent('uid:${thread.otherUid}', _HostThreadBuilder.new)
        .add(
          name: thread.displayName,
          photoUrl: thread.photoUrl,
          preview: thread.previewText,
          at: thread.timestamp,
          waiting: thread.unreadCount > 0,
          eventIds: thread.eventIds,
        );
  }
  for (final thread in whatsappThreads) {
    if (!(includeSource?.call(thread.eventIds) ?? true)) continue;
    final personId = thread.linkedUid == null
        ? 'contact:${thread.contactId}'
        : 'uid:${thread.linkedUid}';
    byPerson
        .putIfAbsent(personId, _HostThreadBuilder.new)
        .add(
          name: thread.displayName,
          preview: thread.lastMessageBody,
          at: thread.lastMessageAt,
          waiting:
              thread.lastMessageDirection ==
              HostWhatsappMessageDirection.inbound,
          eventIds: thread.eventIds,
        );
  }
  final threads = [
    for (final entry in byPerson.entries)
      entry.value.build(entry.key, tonightEventIds, bookedUids),
  ]..sort((a, b) => b.at.compareTo(a.at));
  return List.unmodifiable(threads);
}

class _HostThreadBuilder {
  String name = '';
  String? photoUrl;
  String preview = '';
  DateTime? at;
  bool waiting = false;
  final List<String> eventIds = <String>[];

  void add({
    required String name,
    required String preview,
    required DateTime at,
    required bool waiting,
    required List<String> eventIds,
    String? photoUrl,
  }) {
    this.photoUrl ??= photoUrl;
    if (this.at == null || at.isAfter(this.at!)) {
      this.name = name;
      this.preview = preview;
      this.at = at;
    }
    this.waiting = this.waiting || waiting;
    for (final id in eventIds) {
      if (!this.eventIds.contains(id)) this.eventIds.add(id);
    }
  }

  HostMessageThread build(
    String personId,
    Set<String> tonight,
    Set<String>? bookedUids,
  ) => HostMessageThread(
    personId: personId,
    name: name,
    photoUrl: photoUrl,
    preview: preview,
    at: at!,
    unread: waiting,
    tonight: eventIds.any(tonight.contains),
    eventId: eventIds.isEmpty ? null : eventIds.last,
    eventIds: List.unmodifiable(eventIds),
    booked: bookedUids == null || !personId.startsWith('uid:')
        ? null
        : bookedUids.contains(personId.substring(4)),
  );
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The commands that start this screen's reads again.
@riverpod
HostMessagesReadActions hostMessagesReadActions(Ref ref) =>
    HostMessagesReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostMessagesReadActions {
  HostMessagesReadActions(this._ref);

  final Ref _ref;

  /// Reads Messages again after a failure.
  void retryHostMessagesReads(String organizerId) => _ref
    ..invalidate(uidProvider)
    ..invalidate(watchMatchesForUserProvider)
    ..invalidate(matchStreamProvider)
    ..invalidate(publicProfilesByIdsProvider)
    ..invalidate(watchOrganizersForMessagingByIdsProvider)
    ..invalidate(organizerProgramSummariesStreamProvider(organizerId))
    ..invalidate(hostWhatsappThreadPagesProvider(organizerId))
    ..invalidate(hostSendPagesProvider(organizerId))
    ..invalidate(watchEventsForOrganizerProvider(organizerId))
    ..invalidate(hostFormAutomationRulesProvider(organizerId, null))
    ..invalidate(hostFormAutomationRunPagesProvider(organizerId, null));
}
