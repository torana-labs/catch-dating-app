import 'package:catch_consumer_app/profile/activity/you_activity_body.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'preview.dart';

final _weeks = [
  for (final (week, count) in [(0, 1), (1, 0), (2, 2), (3, 1)])
    (DateTime(2026, 11, 16 + 7 * week), count),
];

void _ignoreRange(YouActivityRange _) {}

void _ignoreTap() {}

@widgetbook.UseCase(
  name: 'Your activity states',
  type: YouActivityBody,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget youActivityBodyStates(BuildContext context) {
  const range = YouActivityRange.month;
  return WidgetbookProfileProfileCatalog(
    title: 'YouActivityBody',
    contractId: 'screen.profile.self.you_activity',
    children: [
      for (final (label, state) in [
        (
          'four nights out, views counted',
          YouActivityState(
            status: YouActivityStatus.content,
            range: range,
            eventsAttended: 4,
            profileViews: 14,
            uniqueViewers: 9,
            chatsStarted: 2,
            eventsByPeriod: _weeks,
            tip: YouActivityTip.keepShowingUp,
          ),
        ),
        (
          'profile views still coming in',
          YouActivityState(
            status: YouActivityStatus.content,
            range: range,
            eventsAttended: 3,
            chatsStarted: 1,
            viewsComing: true,
            eventsByPeriod: _weeks,
            tip: YouActivityTip.viewsStarting,
          ),
        ),
        (
          'no nights out ever',
          const YouActivityState(status: YouActivityStatus.empty, range: range),
        ),
        (
          'no nights out in the range',
          const YouActivityState(
            status: YouActivityStatus.empty,
            range: range,
            attendedBefore: true,
          ),
        ),
        (
          'loading',
          const YouActivityState(
            status: YouActivityStatus.loading,
            range: range,
          ),
        ),
        (
          'load error',
          YouActivityState(
            status: YouActivityStatus.error,
            range: range,
            error: StateError('Failed'),
          ),
        ),
      ])
        WidgetbookProfileStateCard(
          label: label,
          child: WidgetbookProfileSectionFrame(
            height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
            child: YouActivityBody(
              state: state,
              onRange: _ignoreRange,
              onRetry: _ignoreTap,
              onSeeEvents: _ignoreTap,
            ),
          ),
        ),
    ],
  );
}
