import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

// The states the Create, Door, Live console and Insights boards add to
// existing contracts. This file sorts after each contract page it extends,
// so the collected states keep the registry order.

Widget _state(
  BuildContext context, {
  required String label,
  required String description,
  required Widget child,
  bool night = false,
  CatchWindowSize? size,
  double width = WidgetbookPreviewLayout.standardContractWidth,
}) => WidgetbookContractStateCard(
  label: label,
  description: description,
  child: SizedBox(
    width: width,
    child: CatchRoot(
      theme: night ? CatchThemeMode.night : widgetbookThemeOf(context),
      size: size,
      format: CatchFormat.games,
      child: child,
    ),
  ),
);

List<Widget> _scores() => [
  for (final (rank, name, score) in const [
    (1, 'Quizzy Rascals', '41'),
    (2, 'Harbour Lights', '38'),
    (3, 'Vada Pav Theory', '35'),
    (4, 'The Late Ones', '29'),
  ])
    CatchFactRow(label: name, rank: rank, value: score),
];

@widgetbook.UseCase(
  name: 'Board states',
  type: CatchListSection,
  path: '[Core primitives]/Rows',
)
Widget catchSectionBoardStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchSection',
    contractId: 'catch.section',
    states: const ['system-columns'],
    children: [
      _state(
        context,
        label: 'system-columns',
        description: 'Folds back to one column on a phone.',
        size: CatchWindowSize.compact,
        child: CatchListSection(
          title: 'Scores after round one',
          columns: 2,
          children: _scores(),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Board states',
  type: CatchChip,
  path: '[Core primitives]/Choices',
)
Widget catchChipBoardStates(BuildContext context) {
  Widget chip(String label, CatchFormat? dot, {bool selected = false}) =>
      CatchChip.choice(
        label: label,
        selected: selected,
        mode: CatchChipMode.single,
        onPressed: widgetbookNoop,
        dot: dot,
        colourWhenSelected: true,
      );
  return WidgetbookContractFrame(
    title: 'CatchChip',
    contractId: 'catch.chip',
    states: const ['choice-dot', 'choice-colour'],
    children: [
      _state(
        context,
        label: 'choice-dot',
        description: 'A format colour before the label.',
        child: Wrap(
          spacing: CatchSpacing.s2,
          children: [
            chip('Social run', CatchFormat.run),
            chip('Supper', CatchFormat.dinner),
          ],
        ),
      ),
      _state(
        context,
        label: 'choice-colour',
        description: 'Selected, it fills with the format colour.',
        child: chip('Quiz or trivia', CatchFormat.games, selected: true),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Board states',
  type: CatchChoiceTile,
  path: '[Core primitives]/Choices',
)
Widget catchChoiceTileBoardStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchChoiceTile',
    contractId: 'catch.option_card',
    states: const ['tile', 'day', 'trailing', 'add', 'format'],
    children: [
      _state(
        context,
        label: 'tile',
        description: 'A card in a grid with its corner meta and tick.',
        child: const SizedBox(
          width: GeneratedCatchSpacingTokens.s28,
          child: CatchChoiceTile(
            title: 'Table 4',
            subtitle: 'Rascals',
            meta: '4 of 4',
            selected: true,
            onTap: widgetbookNoop,
            variant: CatchChoiceTileVariant.tile,
          ),
        ),
      ),
      _state(
        context,
        label: 'day',
        description: 'The date strip: the chosen day in ink.',
        child: CatchRail(
          label: 'Dates',
          itemWidth: CatchSpacing.s12,
          wrap: CatchRailMode.never,
          children: [
            for (final (day, date) in const [
              ('Mon', '26'),
              ('Tue', '27'),
              ('Wed', '28'),
              ('Thu', '29'),
            ])
              CatchChoiceTile(
                title: day,
                subtitle: date,
                selected: date == '27',
                onTap: widgetbookNoop,
                variant: CatchChoiceTileVariant.day,
              ),
          ],
        ),
      ),
      _state(
        context,
        label: 'trailing',
        description: 'A mark under a date and after corner meta.',
        child: CatchStack(
          gap: CatchStackGap.g12,
          children: [
            CatchRail(
              label: 'Plans',
              itemWidth: CatchSpacing.s12,
              wrap: CatchRailMode.never,
              children: [
                for (final (day, date, booked) in const [
                  ('Mon', '26', true),
                  ('Tue', '27', true),
                  ('Wed', '28', false),
                ])
                  CatchChoiceTile(
                    title: day,
                    subtitle: date,
                    selected: date == '27',
                    onTap: widgetbookNoop,
                    variant: CatchChoiceTileVariant.day,
                    trailing: booked
                        ? const CatchMarker(size: CatchMarkerSize.sm)
                        : const CatchMarker(
                            variant: CatchMarkerVariant.ring,
                            size: CatchMarkerSize.sm,
                          ),
                  ),
              ],
            ),
            const SizedBox(
              width: GeneratedCatchSpacingTokens.s28,
              child: CatchChoiceTile(
                title: 'Table 2',
                subtitle: 'Regulars',
                meta: '3 of 4',
                onTap: widgetbookNoop,
                variant: CatchChoiceTileVariant.tile,
                trailing: CatchMarker(size: CatchMarkerSize.sm),
              ),
            ),
          ],
        ),
      ),
      _state(
        context,
        label: 'add',
        description: 'Dashed, to add a photo or a step.',
        child: const CatchChoiceTile(
          title: 'Add a step',
          onTap: widgetbookNoop,
          variant: CatchChoiceTileVariant.add,
        ),
      ),
      _state(
        context,
        label: 'format',
        description: 'Selected with a format, it fills with that colour.',
        child: const SizedBox(
          width: GeneratedCatchSpacingTokens.s28,
          child: CatchChoiceTile(
            title: 'Supper',
            selected: true,
            format: CatchFormat.dinner,
            onTap: widgetbookNoop,
            variant: CatchChoiceTileVariant.tile,
          ),
        ),
      ),
    ],
  );
}
