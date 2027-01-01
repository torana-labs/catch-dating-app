import 'package:catch_host_app/today/host_today_setup_section.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[P1 product surfaces]/Host/Today/Setup';

Widget _page(List<HostAttentionKind> steps) => CatchRoot(
  child: CatchPageBody(
    child: HostTodaySetupSection(
      items: [
        for (final step in steps)
          HostAttentionItem.onPhone(
            step,
            sourceId: 'organizer-1',
            dueAt: DateTime(2026, 11, 3),
          ),
      ],
      onOpen: (_) {},
      onHide: () {},
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Everything left',
  type: HostTodaySetupSection,
  path: _path,
)
Widget hostTodaySetupAll(BuildContext context) => _page(const [
  HostAttentionKind.firstPerson,
  HostAttentionKind.dressRehearsal,
  HostAttentionKind.organizerPage,
]);

@widgetbook.UseCase(
  name: 'One step left',
  type: HostTodaySetupSection,
  path: _path,
)
Widget hostTodaySetupLast(BuildContext context) =>
    _page(const [HostAttentionKind.organizerPage]);
