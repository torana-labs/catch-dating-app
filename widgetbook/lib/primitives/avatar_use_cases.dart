import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Collection states',
  type: CatchAvatarRow,
  path: '[Core primitives]/People',
)
Widget avatarRowStates(BuildContext context) {
  final countLabelBuilder = ((count) => '+$count');
  const pair = [
    CatchPersonAvatarItem(name: 'Aarav Kapoor'),
    CatchPersonAvatarItem(name: 'Riya Shah'),
  ];
  final eight = [for (var index = 0; index < 4; index++) ...pair];
  return WidgetbookCatalogFrame(
    title: 'CatchAvatarRow',
    catalogId: 'catch.person_avatar.stack',
    children: [
      for (final state in [
        (
          'two-avatars',
          CatchAvatarRow(items: pair, countLabelBuilder: countLabelBuilder),
        ),
        (
          'overflow-count',
          CatchAvatarRow(
            items: eight,
            limit: 2,
            countLabelBuilder: countLabelBuilder,
          ),
        ),
        (
          'empty',
          CatchAvatarRow(items: const [], countLabelBuilder: countLabelBuilder),
        ),
        (
          'count-only',
          CatchAvatarRow(
            items: eight,
            limit: 0,
            countLabelBuilder: countLabelBuilder,
          ),
        ),
        (
          'overflow-hidden',
          CatchAvatarRow(
            items: eight,
            limit: 2,
            showOverflowCount: false,
            countLabelBuilder: countLabelBuilder,
          ),
        ),
      ])
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CatchText(
              state.$1,
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
              maxLines: 1,
            ),
            gapH8,
            state.$2,
          ],
        ),
    ],
  );
}
