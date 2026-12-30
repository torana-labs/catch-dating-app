import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_host_app/today/host_today_setup_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[P1 product surfaces]/Host/Today/Setup';

Widget _page(List<HostTodaySetupStep> steps) => CatchRoot(
  child: CatchPageBody(
    child: HostTodaySetupSection(
      steps: CatchFilled.of(steps)!,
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
Widget hostTodaySetupAll(BuildContext context) =>
    _page(HostTodaySetupStep.values);

@widgetbook.UseCase(
  name: 'One step left',
  type: HostTodaySetupSection,
  path: _path,
)
Widget hostTodaySetupLast(BuildContext context) =>
    _page(const [HostTodaySetupStep.page]);
