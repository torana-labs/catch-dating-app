import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_filter_sheet.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/widgets/compose_review_sheet.dart';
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
