part of 'host_router.dart';

/// The scope a link names: `eventId`, else `programId`, else
/// `scope=general`; null names none.
@visibleForTesting
HostInboxScope? hostInboxScopeForQuery(Map<String, String> query) {
  final eventId = query['eventId']?.trim();
  final programId = query['programId']?.trim();
  if (eventId != null && eventId.isNotEmpty) {
    return HostInboxScope.event(eventId);
  }
  if (programId != null && programId.isNotEmpty) {
    return HostInboxScope.program(programId);
  }
  return query['scope'] == 'general' ? const HostInboxScope.general() : null;
}

HostInboxAudienceSegment _hostInboxSegmentForQuery(Map<String, String> query) =>
    HostInboxAudienceSegment.values.firstWhere(
      (segment) => segment.name == query['segment'],
      orElse: () => HostInboxAudienceSegment.booked,
    );

/// The People tab on the audience route: People, Messages or Forms by
/// `view`, one screen whose switcher only rewrites `view`. Messages reads
/// the open conversation (`threadId`, on a wider window) and the scope the
/// link names. A form's responses keep their own screen through
/// [hostAudienceScreenForUri].
@visibleForTesting
Widget hostPeopleScreenForUri(Uri uri) {
  final query = uri.queryParameters;
  final threadId = query['threadId']?.trim();
  final thread = threadId == null || threadId.isEmpty ? null : threadId;
  final scope = hostInboxScopeForQuery(query);
  return HostPeopleScreen(
    initialOrganizerId: query['organizerId'],
    view: hostAudienceViewFromName(query['view']),
    initialContactId: query['contactId'],
    initialFilter:
        HostPeopleFilter.values.asNameMap()[query['filter']] ??
        HostPeopleFilter.everyone,
    threadId: thread,
    threadScope: thread == null ? null : scope,
    messagesScope: thread == null ? scope : null,
    messagesSegment: _hostInboxSegmentForQuery(query),
  );
}

/// A plain inbox link, or one for a program's conversations, opens the
/// People tab's Messages view on the audience route; conversation, Sends
/// and compose links stay on the inbox route.
String? hostInboxRedirect(Uri uri) {
  final query = uri.queryParameters;
  bool present(String key) => query[key]?.trim().isNotEmpty ?? false;
  if (present('threadId') ||
      query['workspace'] == 'campaigns' ||
      present('eventId')) {
    return null;
  }
  return uri
      .replace(
        path: Routes.hostAudienceScreen.path,
        queryParameters: {...query, 'view': HostAudienceView.messages.name},
      )
      .toString();
}

/// The inbox route: Messages with a conversation open (`threadId`, read in
/// the scope the link names), Messages on a program (`programId`), the
/// compose screen for an event (`eventId`), Sends (`workspace=campaigns`),
/// or Messages.
@visibleForTesting
Widget hostMessagesScreenForUri(Uri uri, {String? initialOrganizerId}) {
  final query = uri.queryParameters;
  final organizerId = initialOrganizerId ?? query['organizerId'];
  bool present(String key) => query[key]?.trim().isNotEmpty ?? false;
  // Sends: a new campaign to a saved audience (`compose=1&audienceId=`),
  // what to send (`compose=choose`), one campaign's report (`campaignId`)
  // and an announcement that prefers the linked `eventId`.
  if (query['workspace'] == 'campaigns') {
    final audienceId = query['audienceId']?.trim();
    final eventId = query['eventId']?.trim();
    final campaignId = query['campaignId']?.trim();
    return HostSendsScreen(
      initialOrganizerId: organizerId,
      initialSavedAudienceId:
          query['compose'] == '1' && audienceId != null && audienceId.isNotEmpty
          ? audienceId
          : null,
      startOnChooser: query['compose'] == 'choose',
      initialCampaignId: campaignId == null || campaignId.isEmpty
          ? null
          : campaignId,
      preferredEventId: eventId == null || eventId.isEmpty ? null : eventId,
    );
  }
  final scope = hostInboxScopeForQuery(query);
  if (present('threadId')) {
    return HostMessagesScreen(
      initialOrganizerId: organizerId,
      threadId: query['threadId']!.trim(),
      threadScope: scope,
    );
  }
  if (scope?.isProgram ?? false) {
    return HostMessagesScreen(
      initialOrganizerId: organizerId,
      initialScope: scope,
      initialSegment: _hostInboxSegmentForQuery(query),
    );
  }
  if (present('eventId')) {
    return HostComposeScreen(
      organizerId: organizerId,
      eventId: query['eventId']!.trim(),
    );
  }
  return HostMessagesScreen(initialOrganizerId: organizerId);
}
