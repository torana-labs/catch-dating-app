import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const double _rowWidth = 320;

Widget _row(String name, String place) => SizedBox(
  width: _rowWidth,
  child: CatchSurface(
    child: CatchIndexRow(
      title: name,
      subtitle: place,
      leading: CatchAvatar.system(size: CatchAvatarSize.md, name: name),
      onTap: () {},
      end: const CatchRowEnd.opens(),
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchDragSurface,
  path: '[Core primitives]/Selection',
)
Widget catchDragSurfaceContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchDragSurface',
    contractId: 'catch.drag_surface',
    states: const ['draggable', 'locked'],
    children: [
      WidgetbookContractStateCard(
        label: 'draggable',
        child: CatchDragSurface<String>(
          data: 'guest-a',
          child: _row('Asha', 'Table 3'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'locked',
        child: CatchDragSurface<String>(
          data: 'guest-b',
          enabled: false,
          child: _row('Ravi', 'Table 5'),
        ),
      ),
    ],
  );
}
