import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_customer_revenue.dart';
import 'package:catch_audience/domain/crm/host_customer_timeline.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';

/// The People boards' night: Tuesday 27 October 2026, early evening.
final peopleNow = DateTime(2026, 10, 27, 18, 30);

final peopleOrganizer = HostOperationsFixtures.primaryOrganizer;

final peopleOrganizerScope = HostPeopleOrganizer(
  scope: HostPeopleScope.ready,
  uid: HostOperationsFixtures.hostUid,
  organizer: peopleOrganizer,
);

HostAudienceContact peopleContact(
  String id,
  String name, {
  int nights = 0,
  DateTime? last,
  Set<HostAudienceSegment> segments = const {},
}) => HostAudienceContact(
  contactId: id,
  displayName: name,
  phoneE164: null,
  email: null,
  identityState: HostAudienceIdentityState.verified,
  identityConfidence: 'verified',
  ambiguousCandidateCount: 0,
  attendedEventCount: nights,
  expectedEventCount: nights,
  lastAttendedAt: last,
  segments: segments,
  whatsappStatus: HostAudiencePermissionStatus.optedIn,
  whatsappAdminSuppressed: false,
  smsStatus: HostAudiencePermissionStatus.unknown,
  sourceCoverage: HostAudienceSourceCoverage.exact,
  revision: 1,
);

final peopleContacts = [
  peopleContact(
    'rk',
    'Rhea Kapoor',
    nights: 6,
    last: DateTime(2026, 10, 20),
    segments: {HostAudienceSegment.regular},
  ),
  peopleContact(
    'dp',
    'Dev Patel',
    segments: {HostAudienceSegment.newToOrganizer},
  ),
  peopleContact(
    'as',
    'Aanya Sharma',
    nights: 11,
    last: DateTime(2026, 10, 27),
    segments: {HostAudienceSegment.regular},
  ),
  peopleContact(
    'kr',
    'Kabir Rao',
    nights: 9,
    last: DateTime(2026, 8, 25),
    segments: {HostAudienceSegment.lapsedRegular},
  ),
  peopleContact(
    'tm',
    'Tara Menon',
    segments: {HostAudienceSegment.newToOrganizer},
  ),
  peopleContact('ss', 'Sameer Shah', nights: 4, last: DateTime(2026, 10, 25)),
  peopleContact('nr', 'Nikhil Rao', nights: 1, last: DateTime(2026, 9, 29)),
];

HostPeopleState peopleState({
  HostPeopleFilter filter = HostPeopleFilter.everyone,
  HostPeopleStatus status = HostPeopleStatus.ready,
  List<HostAudienceContact>? people,
  String search = '',
}) => HostPeopleState(
  status: status,
  filter: filter,
  search: search,
  filters: const [
    HostPeopleFilterCount(filter: HostPeopleFilter.everyone, count: 1284),
    HostPeopleFilterCount(filter: HostPeopleFilter.regulars, count: 84),
    HostPeopleFilterCount(filter: HostPeopleFilter.newFaces, count: 148),
    HostPeopleFilterCount(filter: HostPeopleFilter.drifting, count: 37),
  ],
  groups: const [
    HostPeopleGroup(audienceId: 'came-3', name: 'Came 3+ times', count: 84),
    HostPeopleGroup(audienceId: 'trivia', name: 'Trivia regulars', count: 61),
    HostPeopleGroup(audienceId: 'supper', name: 'Supper club', count: 40),
  ],
  people: status == HostPeopleStatus.ready
      ? people ?? peopleContacts
      : const [],
  matchCount: status == HostPeopleStatus.ready ? 1284 : null,
  canLoadMore:
      status == HostPeopleStatus.ready && (people == null || people.isNotEmpty),
);

/// Regulars who carry either of two tags and reliably come.
HostPeopleState peopleFilteredState({
  List<HostAudienceContact>? people,
  bool canLoadMore = false,
  bool loadingMore = false,
}) => HostPeopleState(
  status: HostPeopleStatus.ready,
  filter: HostPeopleFilter.regulars,
  filters: peopleState().filters,
  groups: peopleState().groups,
  more: const {HostAudienceSegment.reliableAttendee},
  moreCounts: const {
    HostAudienceSegment.reliableAttendee: 212,
    HostAudienceSegment.needsConfirmation: 9,
    HostAudienceSegment.advocate: 31,
    HostAudienceSegment.activeMember: 46,
    HostAudienceSegment.whatsappReachable: 640,
  },
  tags: const [
    HostManualTag(tagId: 'crew', label: 'Core crew'),
    HostManualTag(tagId: 'snacks', label: 'Brings snacks'),
    HostManualTag(tagId: 'photos', label: 'Takes photos'),
  ],
  tagIds: const {'crew', 'snacks'},
  people: people ?? [peopleContacts.first],
  matchCount: people?.length ?? 1,
  atLeast: canLoadMore,
  canLoadMore: canLoadMore,
  loadingMore: loadingMore,
);

HostAudienceEventFact peopleNight(
  String id,
  String title,
  DateTime start, {
  bool came = true,
  String status = 'attended',
}) => HostAudienceEventFact(
  eventId: id,
  displayName: title,
  eventOrigin: HostCustomerEventOrigin.catchNative,
  source: 'attendance',
  status: status,
  checkedIn: came,
  eventStartAt: start,
);

HostAudienceContactDetail peopleDetail({
  List<HostManualTag> tags = const [
    HostManualTag(tagId: 'trivia', label: 'Trivia regular'),
    HostManualTag(tagId: 'friends', label: 'Brings friends'),
    HostManualTag(tagId: 'veg', label: 'Vegetarian'),
  ],
  List<HostAudienceEventFact>? events,
  int nights = 6,
  int missed = 0,
  List<HostCustomerNote>? notes,
  bool notesTruncated = false,
  bool whatsappPaused = false,
}) => HostAudienceContactDetail(
  organizerId: peopleOrganizer.id,
  contactId: 'rk',
  displayName: 'Rhea Kapoor',
  sourceDisplayName: 'Rhea Kapoor',
  displayNameOverride: null,
  phoneE164: null,
  email: null,
  linkedAccount: true,
  identityState: HostAudienceIdentityState.verified,
  identityConfidence: 'verified',
  ambiguousCandidateCount: 0,
  whatsappAdminSuppressed: whatsappPaused,
  whatsappPermission: const HostCustomerWhatsappPermission(
    status: HostAudiencePermissionStatus.optedIn,
    evidenceStatus: HostCustomerPermissionEvidenceStatus.complete,
    receiptId: null,
    source: null,
    sourceFormId: null,
    sourceFormTitle: null,
    decisionAt: null,
    identityStrength: null,
  ),
  origins: const [],
  originsTruncated: false,
  traits: HostCustomerTraits(
    expectedEventCount: nights + missed,
    attendedEventCount: nights,
    cancelledEventCount: 0,
    noShowCount: missed,
    importedEventCount: 0,
    attendanceRate: 1,
    segments: const {HostAudienceSegment.regular},
    whatsappStatus: HostAudiencePermissionStatus.optedIn,
    sourceCoverage: HostAudienceSourceCoverage.exact,
  ),
  revenue: const HostCustomerRevenue(
    coverage: HostCustomerRevenueCoverage.exact,
    amounts: [HostCustomerRevenueAmount(currency: 'INR', amountMinor: 349400)],
  ),
  events:
      events ??
      [
        peopleNight(
          'e1',
          'Tuesday Trivia',
          DateTime(2026, 10, 27, 19, 30),
          came: false,
          status: 'booked',
        ),
        peopleNight('e2', 'Tuesday Trivia', DateTime(2026, 10, 20, 19, 30)),
        peopleNight('e3', 'Social Run', DateTime(2026, 10, 11, 7)),
        peopleNight('e4', 'Long Table Supper', DateTime(2026, 10, 7, 20)),
        peopleNight('e5', 'Tuesday Trivia', DateTime(2026, 3, 3, 19, 30)),
      ],
  eventsTruncated: false,
  manualTags: tags,
  notesTruncated: notesTruncated,
  notes:
      notes ??
      [
        HostCustomerNote(
          noteId: 'n1',
          body:
              'Loves the food round. Asked whether she could write one of the '
              'rounds in December.',
          authorUid: HostOperationsFixtures.hostUid,
          createdAt: DateTime(2026, 10, 20),
          updatedAt: DateTime(2026, 10, 20),
          revision: 1,
        ),
      ],
  timeline: const [],
  timelineTruncated: false,
  timelineCoverage: const HostCustomerTimelineCoverage(
    forms: HostCustomerTimelineCoverageValue.exact,
    events: HostCustomerTimelineCoverageValue.exact,
    sends: HostCustomerTimelineCoverageValue.exact,
    replies: HostCustomerTimelineCoverageValue.exact,
    outreach: HostCustomerTimelineCoverageValue.exact,
  ),
  revision: 3,
);

HostPersonState personState({
  HostAudienceContactDetail? detail,
  HostPersonHistory? history,
}) => HostPersonState(
  status: HostPersonStatus.ready,
  detail: detail ?? peopleDetail(),
  history: history ?? personHistory(),
);

/// Rhea's history: two sources, a yes given in a form for news and offers
/// and a no for event messages, and four messages, one still to be shown.
HostPersonHistory personHistory() => HostPersonHistory(
  status: HostPersonHistoryStatus.ready,
  origins: [
    HostCustomerOrigin(
      originId: 'form',
      sourceKind: HostCustomerOriginSourceKind.hostForm,
      sourceEntityKind: 'hostFormResponse',
      formId: 'supper',
      formTitle: 'Supper club sign-up',
      eventId: null,
      eventTitle: null,
      observedAt: DateTime(2026, 9, 14),
    ),
    HostCustomerOrigin(
      originId: 'booking',
      sourceKind: HostCustomerOriginSourceKind.catchBooking,
      sourceEntityKind: 'eventAttendee',
      formId: null,
      formTitle: null,
      eventId: 'e5',
      eventTitle: 'Tuesday Trivia',
      observedAt: DateTime(2026, 3, 3),
    ),
  ],
  permission: HostCustomerWhatsappPermission(
    status: HostAudiencePermissionStatus.optedIn,
    evidenceStatus: HostCustomerPermissionEvidenceStatus.complete,
    receiptId: 'receipt',
    source: 'organizerForm',
    sourceFormId: 'supper',
    sourceFormTitle: 'Supper club sign-up',
    decisionAt: DateTime(2026, 9, 14),
    identityStrength: 'verifiedPhone',
    purposes: {
      'marketing': HostCustomerWhatsappPurposePermission(
        status: HostAudiencePermissionStatus.optedIn,
        evidenceStatus: HostCustomerPermissionEvidenceStatus.complete,
        receiptId: 'receipt',
        decisionAt: DateTime(2026, 9, 14),
        deliveryAvailable: true,
      ),
      'eventOperations': HostCustomerWhatsappPurposePermission(
        status: HostAudiencePermissionStatus.optedOut,
        evidenceStatus: HostCustomerPermissionEvidenceStatus.complete,
        receiptId: 'receipt-2',
        decisionAt: DateTime(2026, 10, 2),
        deliveryAvailable: false,
      ),
    },
  ),
  messages: [
    personReply(
      'm1',
      'Running 20 late, save me a seat!',
      DateTime(2026, 10, 27, 18, 2),
    ),
    personReply(
      'm2',
      'Your table is by the window. See you at 8.',
      DateTime(2026, 10, 26, 12),
      mine: true,
    ),
    personSend('m3', 'Tuesday Trivia', DateTime(2026, 10, 19, 11)),
    personSend(
      'm4',
      'October dates',
      DateTime(2026, 10, 1, 10),
      kind: HostCustomerTimelineSendKind.campaign,
      status: 'failed',
    ),
  ],
);

HostCustomerReplyTimelineEntry personReply(
  String id,
  String text,
  DateTime at, {
  bool mine = false,
}) => HostCustomerReplyTimelineEntry(
  timelineId: id,
  occurredAt: at,
  transport: HostCustomerReplyTransport.catchChat,
  direction: mine
      ? HostWhatsappMessageDirection.outbound
      : HostWhatsappMessageDirection.inbound,
  bodyPreview: text,
  threadId: 'thread',
);

HostCustomerSendTimelineEntry personSend(
  String id,
  String name,
  DateTime at, {
  HostCustomerTimelineSendKind kind = HostCustomerTimelineSendKind.announcement,
  String status = 'available',
  HostCustomerTimelineObservation observation =
      HostCustomerTimelineObservation.catchActivity,
}) => HostCustomerSendTimelineEntry(
  timelineId: id,
  occurredAt: at,
  sendKind: kind,
  name: name,
  status: status,
  deliveryMode: HostCustomerTimelineDeliveryMode.inCatch,
  observation: observation,
  referenceId: id,
);

/// Notes on Rhea, newest first.
List<HostCustomerNote> personNotes(int count) => [
  for (var i = 0; i < count; i++)
    HostCustomerNote(
      noteId: 'note-$i',
      body: const [
        'Loves the food round. Sits near the front.',
        'Asked about a team table for work.',
        'Came with her cousin the first time.',
      ][i % 3],
      authorUid: 'manager-1',
      createdAt: DateTime(2026, 10, 20 - i),
      updatedAt: DateTime(2026, 10, 20 - i),
      revision: 1,
    ),
];

final messagesThreads = [
  HostMessageThread(
    personId: 'uid:zm',
    name: 'Zoya Merchant',
    preview: 'Can I bring my sister? She’s visiting till Sunday',
    at: DateTime(2026, 10, 27, 19, 12),
    unread: true,
    tonight: true,
    eventId: 'trivia',
  ),
  HostMessageThread(
    personId: 'contact:ib',
    name: 'Ishaan Bose',
    preview: 'Applied to the Sunday run: pace about 6:30',
    at: DateTime(2026, 10, 27, 18, 40),
    unread: true,
  ),
  HostMessageThread(
    personId: 'uid:rk',
    name: 'Rhea Kapoor',
    preview: 'Running 20 late, save me a seat!',
    at: DateTime(2026, 10, 27, 18, 2),
    unread: true,
    tonight: true,
    eventId: 'trivia',
  ),
  HostMessageThread(
    personId: 'uid:as',
    name: 'Aanya Sharma',
    preview: 'Yes, there’s a vegetarian main',
    at: DateTime(2026, 10, 26, 12),
  ),
  HostMessageThread(
    personId: 'uid:tm',
    name: 'Tara Menon',
    preview: 'Is the trivia okay for first timers?',
    at: DateTime(2026, 10, 25, 12),
  ),
];

/// What went out to groups, composed as the app does from its send history:
/// an announcement to tonight's guests, two follower updates (one tracked,
/// with its words) and a campaign to a saved audience.
final groupThreads = composeHostGroupThreads(
  now: peopleNow,
  events: [
    buildEvent(
      id: 'trivia',
      organizerId: peopleOrganizer.id,
      name: 'Tuesday Trivia Night',
      startTime: DateTime(2026, 10, 27, 19, 30),
      endTime: DateTime(2026, 10, 27, 22, 30),
    ),
  ],
  postTexts: const {
    'post-1': 'New dates for November are up. Tables go quickly.',
    'post-2': 'Doors open at 7:30, quiz starts at 8. Teams of four.',
  },
  sends: [
    HostAnnouncementSendSummary(
      broadcastId: 'broadcast-1',
      eventId: 'trivia',
      eventName: 'Tuesday Trivia Night',
      audience: 'booked',
      recipientCount: 28,
      sentAt: DateTime(2026, 10, 27, 18, 20),
      partialFailure: false,
      activityAt: DateTime(2026, 10, 27, 18, 20),
    ),
    for (final (id, at) in [
      ('post-1', DateTime(2026, 10, 25, 18)),
      ('post-2', DateTime(2026, 10, 26, 17, 30)),
    ])
      HostFollowerUpdateSendSummary(
        postId: id,
        eventId: null,
        audience: 'followers',
        status: 'active',
        deliveryStatus: 'completed',
        recipientCount: 143,
        excludedCount: 0,
        activityAvailableCount: 141,
        pushAttemptedCount: 0,
        pushAcceptedCount: 0,
        pushFailedCount: 0,
        pushUnknownCount: 0,
        createdAt: at,
        activityAt: at,
      ),
    HostCampaignSendSummary(
      campaignId: 'campaign-1',
      name: 'November regulars invite',
      status: 'completed',
      savedAudienceId: 'trivia',
      savedAudienceName: 'Trivia regulars',
      segments: const {},
      templateId: 'template-1',
      templateName: 'Weekly invite',
      audienceCounts: const HostCampaignCounts({'total': 40}),
      deliveryCounts: const HostCampaignCounts({
        'sent': 2,
        'delivered': 12,
        'read': 24,
        'replied': 2,
      }),
      scheduledAt: null,
      dispatchedAt: DateTime(2026, 10, 24, 11),
      activityAt: DateTime(2026, 10, 24, 10),
    ),
  ],
);

HostMessagesState messagesState({
  HostMessagesFilter filter = HostMessagesFilter.all,
}) => HostMessagesState(
  status: HostMessagesStatus.ready,
  filter: filter,
  threads: switch (filter) {
    HostMessagesFilter.all => messagesThreads,
    HostMessagesFilter.unread =>
      messagesThreads.where((t) => t.unread).toList(),
    HostMessagesFilter.tonight =>
      messagesThreads.where((t) => t.tonight).toList(),
  },
  groups: [
    if (filter != HostMessagesFilter.unread)
      for (final group in groupThreads)
        if (filter == HostMessagesFilter.all || group.tonight) group,
  ],
  unreadCount: 3,
);

final composeEvent = buildEvent(
  id: 'trivia',
  organizerId: peopleOrganizer.id,
  name: 'Tuesday Trivia Night',
  startTime: DateTime(2026, 11, 10, 19, 30),
  endTime: DateTime(2026, 11, 10, 22, 30),
  meetingPoint: 'Harbour Room',
  capacityLimit: 30,
  eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.pubQuiz),
);

final composeState = HostComposeState(
  status: HostComposeStatus.ready,
  events: [composeEvent],
  event: composeEvent,
  booked: 79,
  waitlisted: 5,
);

HostFormAutomationRule peopleRule(
  String id,
  String name,
  HostFormAutomationTrigger trigger, {
  bool enabled = true,
}) => HostFormAutomationRule(
  ruleId: id,
  organizerId: peopleOrganizer.id,
  formId: null,
  name: name,
  enabled: enabled,
  revision: 2,
  trigger: trigger,
  condition: null,
  actions: const [],
  updatedAt: DateTime(2026, 10),
);

/// The reminder and the thanks, both on.
const eventMessagesState = HostEventMessagesReady(
  ManagerEventSetupPreferences(
    autoMessages: EventAutoMessages(thankYou: true, arrival: true),
  ),
);

final automationsState = HostAutomationsState(
  status: HostAutomationsStatus.ready,
  whatsappOn: true,
  aroundEvents: [
    peopleRule(
      'welcome-in',
      'Welcome when you let someone in',
      HostFormAutomationTrigger.applicationAccepted,
      enabled: false,
    ),
  ],
  keepingPeople: [
    peopleRule(
      'answer',
      'Invite to the next supper',
      HostFormAutomationTrigger.responseSubmitted,
    ),
  ],
  sentThisMonth: 1204,
);

final savedGroupAudience = HostSavedAudience(
  organizerId: peopleOrganizer.id,
  audienceId: 'trivia',
  name: 'Trivia regulars',
  status: 'active',
  definition: const HostSavedAudienceDefinition(
    join: HostSavedAudienceJoin.all,
    predicates: [
      HostSavedAudienceAttendanceCount(
        operator: HostSavedAudienceAttendanceOperator.atLeast,
        eventCount: 3,
      ),
      HostSavedAudienceLastSeenWithinDays(90),
    ],
  ),
  definitionHash: 'hash',
  definitionVersion: 1,
  revision: 4,
  lastPreviewMatchCount: 61,
  lastPreviewAt: DateTime(2026, 10, 20),
  createdAt: DateTime(2026, 9),
  updatedAt: DateTime(2026, 10, 20),
);

/// A group whose only rule is when its people last came.
final savedGroupWithoutAttendance = HostSavedAudience(
  organizerId: peopleOrganizer.id,
  audienceId: 'recent',
  name: 'Came lately',
  status: 'active',
  definition: const HostSavedAudienceDefinition(
    join: HostSavedAudienceJoin.all,
    predicates: [HostSavedAudienceLastSeenWithinDays(90)],
  ),
  definitionHash: 'hash',
  definitionVersion: 1,
  revision: 1,
  lastPreviewMatchCount: null,
  lastPreviewAt: null,
  createdAt: DateTime(2026, 9),
  updatedAt: DateTime(2026, 10, 20),
);

final savedGroupState = HostSavedGroupState(
  status: HostSavedGroupStatus.ready,
  audience: savedGroupAudience,
  preview: HostSavedAudiencePreview(
    audience: savedGroupAudience,
    matchCount: 61,
    reachSummary: const HostAudienceReachSummary(
      inCatch: 40,
      automatic: 15,
      byHand: 4,
      unavailable: 2,
    ),
    sample: const [
      HostSavedAudiencePreviewContact(
        contactId: 'as',
        displayName: 'Aanya Sharma',
      ),
      HostSavedAudiencePreviewContact(
        contactId: 'rk',
        displayName: 'Rhea Kapoor',
      ),
      HostSavedAudiencePreviewContact(
        contactId: 'ss',
        displayName: 'Sameer Shah',
      ),
      HostSavedAudiencePreviewContact(
        contactId: 'ir',
        displayName: 'Ishita Rao',
      ),
    ],
    evaluatedAt: DateTime(2026, 10, 27),
  ),
);

/// Regulars who carry either of two tags, one of them since removed, and
/// reliably come: a group saved from the People list's filters.
final filterGroupState = HostSavedGroupState(
  status: HostSavedGroupStatus.ready,
  audience: HostSavedAudience(
    organizerId: savedGroupAudience.organizerId,
    audienceId: 'crew-regulars',
    name: 'Crew regulars',
    status: 'active',
    definition: const HostSavedAudienceDefinition(
      join: HostSavedAudienceJoin.all,
      predicates: [
        HostSavedAudienceDirectoryFilters(
          segments: {
            HostAudienceSegment.regular,
            HostAudienceSegment.reliableAttendee,
          },
          manualTagIds: {'crew', 'gone'},
        ),
      ],
    ),
    definitionHash: 'hash',
    definitionVersion: 1,
    revision: 1,
    lastPreviewMatchCount: savedGroupAudience.lastPreviewMatchCount,
    lastPreviewAt: savedGroupAudience.lastPreviewAt,
    createdAt: savedGroupAudience.createdAt,
    updatedAt: savedGroupAudience.updatedAt,
  ),
  preview: savedGroupState.preview,
  tagLabels: const {'crew': 'Core crew'},
);

/// A hand-picked group of [count] people, ids p0, p1 and on.
HostSavedAudience handPickedGroupAudience(int count) => HostSavedAudience(
  organizerId: peopleOrganizer.id,
  audienceId: 'picked',
  name: 'Quiz captains',
  status: 'active',
  definition: HostSavedAudienceDefinition(
    join: HostSavedAudienceJoin.all,
    predicates: [
      HostSavedAudienceStaticMembers([for (var i = 0; i < count; i++) 'p$i']),
    ],
  ),
  definitionHash: 'hash',
  definitionVersion: 1,
  revision: 2,
  lastPreviewMatchCount: count,
  lastPreviewAt: DateTime(2026, 10, 20),
  createdAt: DateTime(2026, 9),
  updatedAt: DateTime(2026, 10, 20),
);

/// Tuesday Trivia Night as the Messages scope.
final messagesEventScope = HostInboxScope.event(composeEvent.id);

/// Messages narrowed to Tuesday Trivia Night: two booked people and one
/// prospective one, with [segment] open. With [withThreads] false the
/// roster is known but nobody has written yet.
HostMessagesState messagesEventState({
  HostInboxAudienceSegment segment = HostInboxAudienceSegment.booked,
  bool withThreads = true,
}) {
  final booked = [
    for (final thread in messagesThreads.where((t) => t.eventId == 'trivia'))
      HostMessageThread(
        personId: thread.personId,
        name: thread.name,
        preview: thread.preview,
        at: thread.at,
        unread: thread.unread,
        tonight: thread.tonight,
        eventId: thread.eventId,
        eventIds: const ['trivia'],
        booked: true,
      ),
  ];
  final prospective = [
    HostMessageThread(
      personId: 'uid:tm',
      name: 'Tara Menon',
      preview: 'Is the trivia okay for first timers?',
      at: DateTime(2026, 10, 25, 12),
      eventId: 'trivia',
      eventIds: const ['trivia'],
      booked: false,
    ),
  ];
  return HostMessagesState(
    status: HostMessagesStatus.ready,
    scope: messagesEventScope,
    segment: segment,
    scopes: HostMessagesScopes(events: [composeEvent]),
    threads: !withThreads
        ? const []
        : segment == HostInboxAudienceSegment.booked
        ? booked
        : prospective,
    groups: withThreads && segment == HostInboxAudienceSegment.booked
        ? [groupThreads.first]
        : const [],
    bookedCount: withThreads ? booked.length : 0,
    prospectiveCount: withThreads ? prospective.length : 0,
    unreadCount: 2,
  );
}

/// Messages narrowed to General inquiries: the conversations about no
/// event.
HostMessagesState messagesGeneralState() => HostMessagesState(
  status: HostMessagesStatus.ready,
  scope: const HostInboxScope.general(),
  scopes: HostMessagesScopes(events: [composeEvent]),
  threads: messagesThreads.where((t) => t.eventId == null).toList(),
  unreadCount: 1,
);

/// Messages with nothing to show yet.
const messagesEmptyState = HostMessagesState(status: HostMessagesStatus.ready);

/// Messages that could not be read, with [error] as the reason.
HostMessagesState messagesErrorState(Object error) =>
    HostMessagesState(status: HostMessagesStatus.error, error: error);

final _sendsAt = DateTime(2026, 10, 27, 18);

/// Sends: last night's announcement to the booked guests and one personal
/// WhatsApp handoff waiting to be marked as sent.
final sendsState = HostSendsState(
  history: LivePages(
    items: [
      HostAnnouncementSendSummary(
        broadcastId: 'broadcast-1',
        eventId: composeEvent.id,
        eventName: 'Tuesday Trivia Night',
        audience: 'booked',
        recipientCount: 24,
        sentAt: _sendsAt,
        partialFailure: false,
        activityAt: _sendsAt,
      ),
    ],
    hasMore: false,
  ),
  historyStatus: HostSendsReadStatus.ready,
  tasks: LivePages(
    items: [
      HostManualSendTask(
        organizerId: peopleOrganizer.id,
        taskId: 'task-1',
        contactId: 'contact-rk',
        displayName: 'Rhea Kapoor',
        status: HostManualSendTaskStatus.handoffOpened,
        active: true,
        revision: 1,
        phoneE164: '+919800000001',
        prefillText: 'See you tonight',
        openCount: 1,
        createdAt: _sendsAt,
        updatedAt: _sendsAt,
        openedAt: _sendsAt,
        expiresAt: _sendsAt.add(const Duration(days: 30)),
      ),
    ],
    hasMore: false,
  ),
  tasksStatus: HostSendsReadStatus.ready,
  setupStatus: HostSendsReadStatus.ready,
  quota: 2,
  quotaStatus: HostSendsReadStatus.ready,
  announcement: HostSendsAnnouncement(
    status: HostSendsAnnouncementStatus.ready,
    event: composeEvent,
    booked: 79,
    prospective: 5,
  ),
);
