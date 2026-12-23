import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_filter_sheet.dart';
import 'package:catch_host_app/people/people_state.dart';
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
    onOpenGroup: (_) {},
    onDone: () {},
  ),
);
