import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_contact_message.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/conversation/conversation_history_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_pages_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_program_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_messaging/data/conversation_repository.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/public_profiles_lookup.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'conversation_controller.g.dart';

/// Which conversation to open: the organizer, the person or one of their
/// sources (`uid:`, `contact:`, a Catch conversation id or a WhatsApp
/// thread id), and the scope the link named, if any.
@immutable
class HostConversationRequest {
  const HostConversationRequest({
    required this.organizerId,
    required this.selection,
    this.scope,
  });

  final String organizerId;
  final String selection;

  /// Null reads the scope from the selected source itself.
  final HostInboxScope? scope;

  @override
  bool operator ==(Object other) =>
      other is HostConversationRequest &&
      other.organizerId == organizerId &&
      other.selection == selection &&
      other.scope == scope;

  @override
  int get hashCode => Object.hash(organizerId, selection, scope);
}

/// One WhatsApp conversation while it is open, live: a new customer message
/// or a reply shows without a reload. Null until the thread has a view.
@riverpod
Stream<HostWhatsappThreadDetail?> hostPersonWhatsappDetail(
  Ref ref,
  String organizerId,
  String threadId,
) => ref
    .watch(hostWhatsappRepositoryProvider)
    .watchWhatsappThread(organizerId: organizerId, threadId: threadId);

/// One person's conversation with the organizer, composed from the
/// account, the organizer's events, the Catch conversations listener and
/// its older pages, the WhatsApp threads listener and, per source, the
/// conversation document, its messages and older history, or the live
/// WhatsApp thread. What they were sent with others or automatically joins
/// it once read, and its failure only marks the transcript as partial. A
/// program scope reads only that program's verified
/// identity: no source carries per-message program provenance, so no
/// person is resolved there.
@riverpod
HostConversationState hostConversationController(
  Ref ref,
  HostConversationRequest request,
) {
  final organizerId = request.organizerId;
  final requestedProgramId = request.scope?.programId;
  if (requestedProgramId != null) {
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(hostInboxProgramProvider(organizerId, requestedProgramId)),
    );
    if (read.hasError || read.hasStaleError) {
      return HostConversationState(
        status: HostConversationStatus.error,
        scope: request.scope,
        error: read.error,
      );
    }
    final program = read.value;
    return program == null
        ? HostConversationState(
            status: HostConversationStatus.loading,
            scope: request.scope,
          )
        : HostConversationState(
            status: HostConversationStatus.program,
            scope: request.scope,
            programTitle: program.title,
          );
  }
  final now = ref.watch(appClockProvider).now();
  final account = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
  final uid = account.value;
  final events = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventsForOrganizerProvider(organizerId)),
  );
  final inbox = catchAsyncStateFromAsyncValue(
    ref.watch(hostInboxCatchViewModelProvider),
  );
  final whatsapp = catchAsyncStateFromAsyncValue(
    ref.watch(hostWhatsappThreadPagesProvider(organizerId)),
  );
  final catchThreads = [
    ...?inbox.value?.newMatches,
    ...?inbox.value?.conversations,
  ];
  final loadedWhatsapp = whatsapp.value?.items ?? const [];
  final selected = _selectedById(
    ref,
    request: request,
    uid: uid,
    catchThreads: catchThreads,
    whatsappThreads: loadedWhatsapp,
  );
  if (selected.catchThread case final thread?) catchThreads.add(thread);
  final whatsappThreads = [...loadedWhatsapp, ?selected.whatsappThread];
  final scope = hostConversationScopeFor(
    request: request,
    events: events.value,
    catchThreads: catchThreads,
    whatsappThreads: whatsappThreads,
    now: now,
  );
  final person = scope == null
      ? null
      : composeHostInboxPeople(
              organizerId: organizerId,
              scope: scope,
              // A conversation opens whichever segment the person is in.
              segment: HostInboxAudienceSegment.booked,
              catchThreads: catchThreads,
              whatsappThreads: whatsappThreads,
              participations: null,
            ).people
            .where((person) => person.containsEndpoint(request.selection))
            .firstOrNull;
  if (person == null || scope == null) {
    // No later page can hold an id that its own document does not.
    final waiting =
        (scope == null && !selected.missing && selected.error == null) ||
        inbox.isLoading ||
        whatsapp.isLoading ||
        selected.loading ||
        (uid == null && !account.hasError);
    // A read that failed may be the one that holds the conversation, so it is
    // never said to be gone.
    final failure =
        account.error ??
        selected.error ??
        inbox.error ??
        whatsapp.error ??
        (scope == null ? events.error : null);
    if (failure != null && (!waiting || scope == null)) {
      return HostConversationState(
        status: HostConversationStatus.error,
        scope: scope,
        error: failure,
      );
    }
    return HostConversationState(
      status: waiting
          ? HostConversationStatus.loading
          : HostConversationStatus.unavailable,
      scope: scope,
    );
  }
  return _composeConversation(
    ref,
    person: person,
    scope: scope,
    uid: uid,
    events: events.value,
    now: now,
  );
}

/// A selected Catch conversation or WhatsApp thread that no loaded inbox
/// page holds yet, read by its id, so a person beyond the first page still
/// opens (#1314). A `uid:` or `contact:` selection names no single
/// document, so it waits for the page that holds the person.
({
  ChatThreadPreview? catchThread,
  HostWhatsappThreadSummary? whatsappThread,
  bool loading,
  bool missing,
  Object? error,
})
_selectedById(
  Ref ref, {
  required HostConversationRequest request,
  required String? uid,
  required List<ChatThreadPreview> catchThreads,
  required List<HostWhatsappThreadSummary> whatsappThreads,
}) {
  final id = request.selection;
  if (id.startsWith('uid:') ||
      id.startsWith('contact:') ||
      catchThreads.any((thread) => thread.matchId == id) ||
      whatsappThreads.any((thread) => thread.threadId == id)) {
    return (
      catchThread: null,
      whatsappThread: null,
      loading: false,
      missing: false,
      error: null,
    );
  }
  if (uid == null) {
    return (
      catchThread: null,
      whatsappThread: null,
      loading: true,
      missing: false,
      error: null,
    );
  }
  final organizerId = request.organizerId;
  final match = catchAsyncStateFromAsyncValue(
    ref.watch(matchStreamProvider(id)),
  );
  final detail = catchAsyncStateFromAsyncValue(
    ref.watch(hostPersonWhatsappDetailProvider(organizerId, id)),
  );
  final inquiry = match.value;
  if (inquiry != null &&
      inquiry.organizerId == organizerId &&
      inquiry.isOrganizerHostInquiry &&
      !inquiry.isBlocked &&
      !inquiry.isClosed &&
      (inquiry.user1Id == uid || inquiry.user2Id == uid)) {
    final profiles = catchAsyncStateFromAsyncValue(
      ref.watch(
        publicProfilesByIdsProvider(
          PublicProfilesQuery([inquiry.otherId(uid)]),
        ),
      ),
    );
    if (profiles.isLoading) {
      return (
        catchThread: null,
        whatsappThread: null,
        loading: true,
        missing: false,
        error: null,
      );
    }
    return (
      catchThread: chatThreadPreviewForMatch(
        inquiry,
        uid,
        isHostViewer: true,
        organizersById: const {},
        profilesByUid: profiles.value ?? const {},
      ),
      whatsappThread: null,
      loading: false,
      missing: false,
      error: null,
    );
  }
  final thread = detail.value;
  if (thread != null && thread.organizerId == organizerId) {
    if (thread.summary case final summary?) {
      return (
        catchThread: null,
        whatsappThread: summary,
        loading: false,
        missing: false,
        error: null,
      );
    }
  }
  final loading = match.isLoading || detail.isLoading;
  // A source this account may not read holds nothing for it: that is gone,
  // not a failure to try again.
  final error = [
    for (final read in [match, detail])
      if (read.error case final error? when !isPermissionDenied(error)) error,
  ].firstOrNull;
  return (
    catchThread: null,
    whatsappThread: null,
    loading: loading,
    missing: !loading && error == null,
    error: loading ? null : error,
  );
}

/// The scope a conversation opens in: the one the link named, else the
/// selected source's own latest event, else General. Null while the
/// sources that answer it are still loading.
HostInboxScope? hostConversationScopeFor({
  required HostConversationRequest request,
  required List<Event>? events,
  required List<ChatThreadPreview> catchThreads,
  required List<HostWhatsappThreadSummary> whatsappThreads,
  required DateTime now,
}) {
  final requested = request.scope;
  if (requested != null) {
    if (requested.eventId == null || events == null) return requested;
    return resolveHostInboxScope(
      events: events,
      now: now,
      requestedScope: requested,
    );
  }
  final selection = request.selection;
  final uid = selection.startsWith('uid:') ? selection.substring(4) : null;
  final contactId = selection.startsWith('contact:')
      ? selection.substring(8)
      : null;
  List<String>? eventIds;
  for (final thread in catchThreads) {
    if (thread.matchId == selection || thread.otherUid == uid) {
      eventIds = thread.eventIds;
      break;
    }
  }
  for (final thread in whatsappThreads) {
    if (eventIds != null) break;
    if (thread.threadId == selection ||
        thread.contactId == contactId ||
        (uid != null && thread.linkedUid == uid)) {
      eventIds = thread.eventIds;
    }
  }
  if (eventIds == null) return null;
  return eventIds.isEmpty
      ? const HostInboxScope.general()
      : HostInboxScope.event(eventIds.last);
}

HostConversationState _composeConversation(
  Ref ref, {
  required HostInboxPerson person,
  required HostInboxScope scope,
  required String? uid,
  required List<Event>? events,
  required DateTime now,
}) {
  final messages = <HostConversationMessage>[];
  final routes = <HostConversationRoute>[];
  final older = <HostConversationOlder>[];
  final catchMessages = <String, List<ChatMessage>>{};
  final latest = <String, String>{};
  final whatsappDetails = <String, HostWhatsappThreadDetail>{};
  var partial = false;
  var sharedScope = false;
  DateTime? nextWindowClose;
  for (final source in person.catchThreads) {
    final match = catchAsyncStateFromAsyncValue(
      ref.watch(matchStreamProvider(source.matchId)),
    ).value;
    final valid =
        uid != null &&
        match != null &&
        match.organizerId == person.organizerId &&
        (match.user1Id == uid || match.user2Id == uid) &&
        match.isOrganizerHostInquiry &&
        match.otherId(uid) == person.linkedUid;
    if (!valid) {
      partial = true;
      continue;
    }
    sharedScope |= source.eventIds.length > 1;
    final live = catchAsyncStateFromAsyncValue(
      ref.watch(watchConversationMessagesProvider(source.matchId)),
    );
    if (live.isLoading || live.hasError || live.hasStaleError) partial = true;
    final history = ref.watch(hostConversationHistoryProvider(source.matchId));
    if (history.canLoadMore(live.value?.length ?? 0)) {
      older.add(
        HostConversationOlder(
          conversationId: source.matchId,
          loading: history.loading,
          failed: history.error != null,
        ),
      );
    }
    final values =
        {
          for (final message in history.messages) message.id: message,
          for (final message in live.value ?? const <ChatMessage>[])
            message.id: message,
        }.values.toList()..sort(
          (a, b) => (a.sentAt ?? _unsent).compareTo(b.sentAt ?? _unsent),
        );
    catchMessages[source.matchId] = values;
    routes.add(
      HostConversationRoute(
        key: 'catch:${source.matchId}',
        channel: HostConversationChannel.catchApp,
        sourceId: source.matchId,
        available: !match.isBlocked && !match.isClosed,
        lastInboundAt: values
            .where((message) => message.senderId != uid)
            .lastOrNull
            ?.sentAt,
        date: person.catchThreads.length == 1 ? null : source.timestamp,
      ),
    );
    if (values.lastOrNull?.id case final id?) latest[source.matchId] = id;
    for (final message in values) {
      messages.add(
        HostConversationMessage(
          id: 'catch:${source.matchId}/${message.id}',
          text: message.text,
          imageUrl: message.imageUrl,
          sentAt: message.sentAt,
          mine: message.senderId == uid,
          channel: HostConversationChannel.catchApp,
        ),
      );
    }
  }
  for (final source in person.whatsappThreads) {
    final detail = catchAsyncStateFromAsyncValue(
      ref.watch(
        hostPersonWhatsappDetailProvider(person.organizerId, source.threadId),
      ),
    ).value;
    if (detail == null ||
        detail.organizerId != person.organizerId ||
        detail.contactId != source.contactId ||
        detail.linkedUid != person.linkedUid) {
      partial = true;
      continue;
    }
    final key = 'whatsapp:${source.threadId}';
    whatsappDetails[key] = detail;
    final open =
        detail.serviceWindowOpen && detail.serviceWindowExpiresAt.isAfter(now);
    routes.add(
      HostConversationRoute(
        key: key,
        channel: HostConversationChannel.whatsapp,
        sourceId: source.threadId,
        available: open,
        lastInboundAt: detail.lastInboundAt,
        date: person.whatsappThreads.length == 1 ? null : source.lastMessageAt,
      ),
    );
    if (open &&
        (nextWindowClose == null ||
            detail.serviceWindowExpiresAt.isBefore(nextWindowClose))) {
      nextWindowClose = detail.serviceWindowExpiresAt;
    }
    sharedScope |= source.eventIds.length > 1;
    for (final message in detail.messages) {
      messages.add(
        HostConversationMessage(
          id: '$key/${message.messageId}',
          text: message.body,
          sentAt: message.occurredAt,
          mine: message.direction == HostWhatsappMessageDirection.outbound,
          channel: HostConversationChannel.whatsapp,
        ),
      );
    }
  }
  final received = catchAsyncStateFromAsyncValue(
    ref.watch(_receivedMessagesOf(person)),
  );
  if (received.hasError || (received.value?.partial ?? false)) partial = true;
  // While older messages wait to be loaded, what was sent before the oldest
  // shown waits with them, so nothing is missing between two bubbles.
  DateTime? shownFrom;
  for (final source in older) {
    final first = catchMessages[source.conversationId]?.firstOrNull?.sentAt;
    if (first == null) continue;
    if (shownFrom == null || first.isAfter(shownFrom)) shownFrom = first;
  }
  for (final message
      in received.value?.messages ?? const <HostContactMessage>[]) {
    if (shownFrom != null && message.sentAt.isBefore(shownFrom)) continue;
    messages.add(HostConversationMessage.received(message));
  }
  messages.sort((a, b) {
    final byTime = (a.sentAt ?? _unsent).compareTo(b.sentAt ?? _unsent);
    return byTime == 0 ? a.id.compareTo(b.id) : byTime;
  });
  final actionConversationId = catchMessages.keys.firstOrNull;
  return HostConversationState(
    status: HostConversationStatus.ready,
    person: person,
    scope: scope,
    eventTitle: events
        ?.where((event) => event.id == scope.eventId)
        .firstOrNull
        ?.title,
    messages: List.unmodifiable(messages),
    routes: List.unmodifiable(routes),
    older: List.unmodifiable(older),
    partial: partial,
    sharedScope: sharedScope,
    actionConversationId: person.linkedUid == null
        ? null
        : actionConversationId,
    actionMessages: actionConversationId == null
        ? const <ChatMessage>[]
        : catchMessages[actionConversationId]!,
    latestByConversation: Map.unmodifiable(latest),
    whatsappThreads: Map.unmodifiable(whatsappDetails),
    nextWindowClose: nextWindowClose,
  );
}

/// What [person] was sent with others or automatically. Their WhatsApp
/// contact answers for their app account too, so one id is enough.
HostContactMessagesProvider _receivedMessagesOf(HostInboxPerson person) {
  final contactId = person.whatsappThreads.firstOrNull?.contactId;
  return hostContactMessagesProvider(
    person.organizerId,
    contactId: contactId,
    linkedUid: contactId == null ? person.linkedUid : null,
  );
}

/// A message still waiting for its server time sorts last.
final _unsent = DateTime(9999);

/// The conversation commands: mark a Catch conversation read and reply on
/// a WhatsApp thread. Catch replies and photos go through the shared chat
/// controller.
@riverpod
HostConversationCommands hostConversationCommands(Ref ref) =>
    HostConversationCommands(ref);

class HostConversationCommands {
  const HostConversationCommands(this._ref);

  final Ref _ref;

  Future<void> markRead(String conversationId, String uid) => _ref
      .read(conversationRepositoryProvider)
      .markRead(conversationId: conversationId, uid: uid);

  /// The conversation and inbox listeners deliver the saved reply.
  Future<void> reply({
    required String organizerId,
    required HostWhatsappThreadDetail thread,
    required String body,
    required String idempotencyKey,
  }) => _ref
      .read(hostWhatsappRepositoryProvider)
      .sendWhatsappReply(
        organizerId: organizerId,
        thread: thread,
        body: body,
        idempotencyKey: idempotencyKey,
      );
}

/// The commands that start this screen's reads again.
@riverpod
HostConversationReadActions hostConversationReadActions(Ref ref) =>
    HostConversationReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostConversationReadActions {
  HostConversationReadActions(this._ref);

  final Ref _ref;

  /// Reads a conversation again after a failure: the program, or the
  /// conversation lists, or each source document, its messages, each
  /// WhatsApp thread and what they were sent with others.
  void retryHostConversationReads(
    HostConversationRequest request,
    HostConversationState state,
  ) {
    final organizerId = request.organizerId;
    if (request.scope?.programId case final programId?) {
      _ref.invalidate(organizerProgramViewStreamProvider(programId));
      return;
    }
    final person = state.person;
    if (person == null) {
      _ref
        ..invalidate(uidProvider)
        ..invalidate(watchEventsForOrganizerProvider(organizerId))
        ..invalidate(watchMatchesForUserProvider)
        ..invalidate(publicProfilesByIdsProvider)
        ..invalidate(watchOrganizersForMessagingByIdsProvider)
        ..invalidate(hostWhatsappThreadPagesProvider(organizerId));
      final selection = request.selection;
      if (!selection.startsWith('uid:') && !selection.startsWith('contact:')) {
        _ref
          ..invalidate(matchStreamProvider(selection))
          ..invalidate(
            hostPersonWhatsappDetailProvider(organizerId, selection),
          );
      }
      return;
    }
    _ref.invalidate(_receivedMessagesOf(person));
    for (final source in person.catchThreads) {
      _ref
        ..invalidate(matchStreamProvider(source.matchId))
        ..invalidate(watchConversationMessagesProvider(source.matchId));
    }
    for (final source in person.whatsappThreads) {
      _ref.invalidate(
        hostPersonWhatsappDetailProvider(organizerId, source.threadId),
      );
    }
  }
}
