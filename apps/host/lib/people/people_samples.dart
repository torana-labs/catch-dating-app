import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_customer_revenue.dart';
import 'package:catch_audience/domain/crm/host_customer_timeline.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_ui/catch_ui.dart';

/// Made-up records of the usual shape and length, which the People pages load
/// as grey shapes. Nobody ever reads them.
final _sampleDate = DateTime(2026);

final hostPeopleSample = HostPeopleState(
  status: HostPeopleStatus.ready,
  people: [
    for (var person = 0; person < 6; person += 1)
      HostAudienceContact(
        contactId: 'sample-$person',
        displayName: CatchSkeleton.samplePersonName,
        phoneE164: null,
        email: null,
        identityState: HostAudienceIdentityState.unlinked,
        identityConfidence: 'none',
        ambiguousCandidateCount: 0,
        attendedEventCount: 3,
        expectedEventCount: 3,
        lastAttendedAt: _sampleDate,
        segments: const {},
        whatsappStatus: HostAudiencePermissionStatus.unknown,
        whatsappAdminSuppressed: false,
        smsStatus: HostAudiencePermissionStatus.unknown,
        sourceCoverage: HostAudienceSourceCoverage.exact,
        revision: 0,
      ),
  ],
);

final hostPersonSample = HostPersonState(
  status: HostPersonStatus.ready,
  detail: HostAudienceContactDetail(
    organizerId: 'sample',
    contactId: 'sample',
    displayName: CatchSkeleton.samplePersonName,
    sourceDisplayName: CatchSkeleton.samplePersonName,
    displayNameOverride: null,
    phoneE164: null,
    email: null,
    linkedAccount: false,
    identityState: HostAudienceIdentityState.unlinked,
    identityConfidence: 'none',
    ambiguousCandidateCount: 0,
    whatsappAdminSuppressed: false,
    whatsappPermission: const HostCustomerWhatsappPermission(
      status: HostAudiencePermissionStatus.unknown,
      evidenceStatus: HostCustomerPermissionEvidenceStatus.unavailable,
      receiptId: null,
      source: null,
      sourceFormId: null,
      sourceFormTitle: null,
      decisionAt: null,
      identityStrength: null,
    ),
    origins: const [],
    originsTruncated: false,
    traits: const HostCustomerTraits(
      expectedEventCount: 3,
      attendedEventCount: 3,
      cancelledEventCount: 0,
      noShowCount: 0,
      importedEventCount: 0,
      attendanceRate: null,
      segments: {},
      whatsappStatus: HostAudiencePermissionStatus.unknown,
      sourceCoverage: HostAudienceSourceCoverage.exact,
    ),
    revenue: const HostCustomerRevenue(
      coverage: HostCustomerRevenueCoverage.exact,
      amounts: [
        HostCustomerRevenueAmount(
          currency: defaultCurrencyCode,
          amountMinor: 100000,
        ),
      ],
    ),
    events: const [],
    eventsTruncated: false,
    notes: [
      HostCustomerNote(
        noteId: 'sample',
        body: CatchSkeleton.sampleDescriptionText,
        authorUid: 'sample',
        createdAt: _sampleDate,
        updatedAt: _sampleDate,
        revision: 0,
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
    revision: 0,
  ),
  history: const HostPersonHistory(status: HostPersonHistoryStatus.ready),
);

final _sampleAudience = HostSavedAudience(
  organizerId: 'sample',
  audienceId: 'sample',
  name: CatchSkeleton.sampleRecordTitle,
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
  definitionHash: 'sample',
  definitionVersion: 0,
  revision: 0,
  lastPreviewMatchCount: null,
  lastPreviewAt: null,
  createdAt: _sampleDate,
  updatedAt: _sampleDate,
);

final hostSavedGroupPreviewSample = HostSavedAudiencePreview(
  audience: _sampleAudience,
  matchCount: 10,
  reachSummary: const HostAudienceReachSummary(
    inCatch: 0,
    automatic: 0,
    byHand: 0,
    unavailable: 0,
  ),
  sample: [
    for (var person = 0; person < 4; person += 1)
      HostSavedAudiencePreviewContact(
        contactId: 'sample-$person',
        displayName: CatchSkeleton.samplePersonName,
      ),
  ],
  evaluatedAt: _sampleDate,
);

final hostSavedGroupSample = HostSavedGroupState(
  status: HostSavedGroupStatus.ready,
  audience: _sampleAudience,
  preview: hostSavedGroupPreviewSample,
);

/// The people of a hand-picked group, which arrive after the group.
final List<HostSavedGroupMember> hostSavedGroupMembersSample = [
  for (var person = 0; person < 4; person += 1)
    (contactId: 'sample-$person', displayName: CatchSkeleton.samplePersonName),
];

final hostDuplicatesSample = HostDuplicatesState(
  status: HostDuplicatesStatus.ready,
  pairs: [
    for (var pair = 0; pair < 2; pair += 1)
      HostContactMergeCandidate(
        candidateId: 'sample-$pair',
        contacts: [
          for (var contact = 0; contact < 2; contact += 1)
            HostContactMergeCandidateContact(
              contactId: 'sample-$pair-$contact',
              displayName: CatchSkeleton.samplePersonName,
              phoneE164: '+00000000000',
              email: null,
              linkedAccount: false,
              primarySource: 'hostImport',
              revision: 0,
            ),
        ],
        matchKinds: const {HostContactMergeMatchKind.sameVerifiedPhone},
        confidence: HostContactMergeConfidence.verified,
        sourceKinds: const {},
        sharedEventIds: const [],
        sharedEventCount: 2,
        updatedAt: _sampleDate,
        decisionState: HostContactMergeDecisionState.none,
        decisionRevision: null,
        canReopen: false,
      ),
  ],
);

HostFormAutomationRule _sampleRule(
  String id,
  HostFormAutomationTrigger trigger,
) => HostFormAutomationRule(
  ruleId: id,
  organizerId: 'sample',
  formId: null,
  name: CatchSkeleton.sampleRecordTitle,
  enabled: false,
  revision: 0,
  trigger: trigger,
  condition: null,
  actions: const [],
  updatedAt: _sampleDate,
);

final hostAutomationsSample = HostAutomationsState(
  status: HostAutomationsStatus.ready,
  aroundEvents: [
    _sampleRule('sample-1', HostFormAutomationTrigger.eventAttended),
    _sampleRule('sample-2', HostFormAutomationTrigger.eventAttended),
  ],
  keepingPeople: [
    _sampleRule('sample-3', HostFormAutomationTrigger.responseSubmitted),
  ],
);

final hostComposeSample = HostComposeState(
  status: HostComposeStatus.ready,
  event: Event(
    id: 'sample',
    organizerId: 'sample',
    name: CatchSkeleton.sampleRecordTitle,
    startTime: _sampleDate,
    endTime: _sampleDate,
    meetingPoint: CatchSkeleton.sampleLocationText,
    distanceKm: 0,
    pace: PaceLevel.easy,
    capacityLimit: 20,
    description: '',
    priceInPaise: 0,
  ),
  booked: 20,
);

final hostMessagesSample = HostMessagesState(
  status: HostMessagesStatus.ready,
  threads: [
    for (var thread = 0; thread < 6; thread += 1)
      HostMessageThread(
        personId: 'sample-$thread',
        name: CatchSkeleton.samplePersonName,
        preview: CatchSkeleton.sampleDescriptionText,
        at: _sampleDate,
      ),
  ],
);

final hostRemovedPeopleSample = HostRemovedPeople(
  truncated: false,
  people: [
    for (var person = 0; person < 3; person += 1)
      HostRemovedPerson(
        contactId: 'sample-$person',
        displayName: CatchSkeleton.samplePersonName,
        removedAt: _sampleDate,
        revision: 0,
      ),
  ],
);

final hostPersonHistorySample = [
  for (var message = 0; message < 3; message += 1)
    HostCustomerReplyTimelineEntry(
      timelineId: 'sample-$message',
      occurredAt: _sampleDate,
      transport: HostCustomerReplyTransport.catchChat,
      threadId: 'sample',
      direction: HostWhatsappMessageDirection.inbound,
      bodyPreview: CatchSkeleton.sampleDescriptionText,
    ),
];
