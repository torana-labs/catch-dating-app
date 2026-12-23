import 'package:catch_host_app/people/automations_controller.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/messages_filter_sheet.dart';
import 'package:catch_host_app/people/messages_menu.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/parts/group_thread_row.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/People/Messages';

const _organizerId = 'preview-organizer';

final _now = DateTime(2026, 10, 27, 19, 20);

@widgetbook.UseCase(name: 'Audiences', type: HostGroupThreadRow, path: _path)
Widget hostGroupThreadRows(BuildContext context) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  child: CatchRoot(
    child: CatchPageBody(
      child: CatchSection.divided(
        children: [
          for (final (name, badge, preview, time, size) in const [
            (
              'Tuesday Trivia Night',
              'Guests',
              'You sent an announcement',
              '6:20 PM',
              '28 people',
            ),
            (
              'Tuesday Trivia Night',
              'Guests and waitlist',
              'You sent an announcement',
              '5:10 PM',
              '33 people',
            ),
            (
              'Followers',
              null,
              'You: Doors open at 7:30, quiz starts at 8. Teams of four.',
              'Mon',
              '143 people',
            ),
            (
              'Trivia regulars',
              'Saved group',
              'You sent November regulars invite',
              'Sat',
              null,
            ),
          ])
            HostGroupThreadRow(
              name: name,
              badge: badge,
              preview: preview,
              time: time,
              size: size,
              onTap: () {},
            ),
        ],
      ),
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Unread on, one event',
  type: HostMessagesFilterSheet,
  path: _path,
)
Widget hostMessagesFilterSheet(BuildContext context) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(
    child: HostMessagesFilterSheet(
      state: HostMessagesState(
        status: HostMessagesStatus.ready,
        filter: HostMessagesFilter.unread,
        unreadCount: 3,
        scopes: HostMessagesScopes(
          events: [
            buildEvent(
              id: 'trivia',
              name: 'Tuesday Trivia Night',
              startTime: DateTime(2026, 11, 10, 19, 30),
              endTime: DateTime(2026, 11, 10, 22, 30),
            ),
          ],
        ),
      ),
      onFilter: (_) {},
      onScope: (_) {},
      onDone: () {},
    ),
  ),
);

@widgetbook.UseCase(name: 'No rules on', type: HostMessagesMenu, path: _path)
Widget hostMessagesMenu(BuildContext context) => ProviderScope(
  overrides: [
    hostAutomationsControllerProvider(
      _organizerId,
      DateTime(_now.year, _now.month),
    ).overrideWithValue(
      const HostAutomationsState(status: HostAutomationsStatus.ready),
    ),
  ],
  child: CatchRoot(
    child: Center(
      child: HostMessagesMenu(organizerId: _organizerId, now: _now),
    ),
  ),
);
