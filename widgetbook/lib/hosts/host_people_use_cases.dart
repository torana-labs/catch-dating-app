import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_customer_timeline.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_filter_sheet.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/compose_review_sheet.dart';
import 'package:catch_host_app/people/widgets/person_history_section.dart';
import 'package:catch_host_app/people/widgets/removed_people_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/People/List';

const _filters = [
  HostPeopleFilterCount(filter: HostPeopleFilter.everyone, count: 1284),
  HostPeopleFilterCount(filter: HostPeopleFilter.regulars, count: 84),
  HostPeopleFilterCount(filter: HostPeopleFilter.newFaces, count: 148),
  HostPeopleFilterCount(filter: HostPeopleFilter.drifting, count: 37),
];

const _groups = [
  HostPeopleGroup(audienceId: 'came-3', name: 'Came 3+ times', count: 84),
  HostPeopleGroup(audienceId: 'trivia', name: 'Trivia regulars', count: 61),
];

Widget _phone(Widget child) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(child: child),
);

@widgetbook.UseCase(
  name: 'Nobody matches, Regulars on',
  type: HostPeopleBody,
  path: _path,
)
Widget hostPeopleBody(BuildContext context) => _phone(
  CatchScreen(
    body: HostPeopleBody(
      state: const HostPeopleState(
        status: HostPeopleStatus.ready,
        filter: HostPeopleFilter.regulars,
        filters: _filters,
        matchCount: 0,
      ),
      onSearch: (_) {},
      onFilters: () {},
      onOpenPerson: (_) {},
      onLoadMore: () {},
      onClearFilters: () {},
      onShareForm: () {},
      onCreateEvent: () {},
      onRetry: () {},
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Regulars on, saved groups',
  type: HostPeopleFilterSheet,
  path: _path,
)
Widget hostPeopleFilterSheet(BuildContext context) => _phone(
  HostPeopleFilterSheet(
    state: const HostPeopleState(
      status: HostPeopleStatus.ready,
      filter: HostPeopleFilter.regulars,
      filters: _filters,
      groups: _groups,
    ),
    onFilter: (_) {},
    onOpenRemoved: () {},
    onMore: (_) {},
    onTag: (_) {},
    onReset: () {},
    onSaveAsGroup: () {},
    onOpenGroup: (_) {},
    onDone: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Tags and filters on together',
  type: HostPeopleFilterSheet,
  path: _path,
)
Widget hostPeopleFilterSheetCombined(BuildContext context) => _phone(
  HostPeopleFilterSheet(
    state: const HostPeopleState(
      status: HostPeopleStatus.ready,
      filter: HostPeopleFilter.regulars,
      filters: _filters,
      groups: _groups,
      more: {HostAudienceSegment.reliableAttendee},
      moreCounts: {
        HostAudienceSegment.reliableAttendee: 212,
        HostAudienceSegment.needsConfirmation: 9,
        HostAudienceSegment.activeMember: 46,
      },
      tags: [
        HostManualTag(tagId: 'crew', label: 'Core crew'),
        HostManualTag(tagId: 'snacks', label: 'Brings snacks'),
      ],
      tagIds: {'crew'},
    ),
    onFilter: (_) {},
    onMore: (_) {},
    onTag: (_) {},
    onReset: () {},
    onSaveAsGroup: () {},
    onOpenRemoved: () {},
    onOpenGroup: (_) {},
    onDone: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Two people to restore',
  type: HostRemovedPeopleSheet,
  path: _path,
)
Widget hostRemovedPeopleSheet(BuildContext context) => _phone(
  HostRemovedPeopleSheet(
    removed: HostRemovedPeople(
      truncated: false,
      people: [
        HostRemovedPerson(
          contactId: 'ishaan',
          displayName: 'Ishaan Bose',
          removedAt: DateTime(2026, 10, 21),
          revision: 3,
        ),
        HostRemovedPerson(
          contactId: 'nameless',
          displayName: null,
          removedAt: DateTime(2026, 10, 18),
          revision: 1,
        ),
      ],
    ),
    failed: false,
    restoring: false,
    onRestore: (_) {},
    onRetry: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Reached, with a note',
  type: PeopleCallRow,
  path: _path,
)
Widget peopleCallRow(BuildContext context) => PeopleCallRow(
  call: HostCustomerOutreach(
    outreachId: 'call-1',
    channel: HostCustomerOutreachChannel.phoneCall,
    outcome: HostCustomerOutreachOutcome.reached,
    note: 'Will bring two friends in November.',
    authorUid: 'manager-1',
    occurredAt: DateTime(2026, 10, 21),
    createdAt: DateTime(2026, 10, 21),
    updatedAt: DateTime(2026, 10, 21),
    revision: 1,
  ),
);

@widgetbook.UseCase(
  name: 'Ready to send',
  type: HostComposeReviewSheet,
  path: _path,
)
Widget hostComposeReviewSheet(BuildContext context) => _phone(
  const HostComposeReviewSheet(
    review: EventUpdateReview(
      status: EventUpdateStatus.ready,
      previewHash: 'hash',
      headline: 'Send an update to 74 guests of Tuesday Trivia Night.',
      lines: ['Text: Doors open at 7:45, fifteen minutes later than planned.'],
      recipientCount: 74,
      partial: false,
    ),
  ),
);

final _messages = [
  HostCustomerReplyTimelineEntry(
    timelineId: 'reply',
    occurredAt: DateTime(2026, 10, 27, 18, 2),
    transport: HostCustomerReplyTransport.catchChat,
    direction: HostWhatsappMessageDirection.inbound,
    bodyPreview: 'Running 20 late, save me a seat!',
    threadId: 'thread',
  ),
  HostCustomerSendTimelineEntry(
    timelineId: 'update',
    occurredAt: DateTime(2026, 10, 19, 11),
    sendKind: HostCustomerTimelineSendKind.announcement,
    name: 'Tuesday Trivia',
    status: 'available',
    deliveryMode: HostCustomerTimelineDeliveryMode.inCatch,
    observation: HostCustomerTimelineObservation.catchActivity,
    referenceId: 'update',
  ),
];

@widgetbook.UseCase(
  name: 'Their message and an update',
  type: HostPersonMessagesSection,
  path: _path,
)
Widget hostPersonMessages(BuildContext context) => _phone(
  HostPersonMessagesSection(
    history: HostPersonHistory(
      status: HostPersonHistoryStatus.ready,
      messages: _messages,
    ),
    onMessage: () {},
    onRetry: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Could not be read',
  type: HostPersonMessagesSection,
  path: _path,
)
Widget hostPersonMessagesError(BuildContext context) => _phone(
  HostPersonMessagesSection(
    history: const HostPersonHistory(status: HostPersonHistoryStatus.error),
    onMessage: () {},
    onRetry: () {},
  ),
);

@widgetbook.UseCase(
  name: 'A form and a booking',
  type: HostPersonOriginsSection,
  path: _path,
)
Widget hostPersonOrigins(BuildContext context) => _phone(
  HostPersonOriginsSection(
    onRetry: () {},
    history: HostPersonHistory(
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
          eventId: 'trivia',
          eventTitle: 'Tuesday Trivia',
          observedAt: DateTime(2026, 3, 3),
        ),
      ],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Nothing on record, stopped by the team',
  type: HostPersonWhatsappSection,
  path: _path,
)
Widget hostPersonWhatsapp(BuildContext context) => _phone(
  const HostPersonWhatsappSection(
    paused: true,
    permission: HostCustomerWhatsappPermission(
      status: HostAudiencePermissionStatus.unknown,
      evidenceStatus: HostCustomerPermissionEvidenceStatus.unavailable,
      receiptId: null,
      source: null,
      sourceFormId: null,
      sourceFormTitle: null,
      decisionAt: null,
      identityStrength: null,
    ),
  ),
);
