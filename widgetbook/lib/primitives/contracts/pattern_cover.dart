import 'package:catch_test_support/design_fixtures/widgetbook_palette_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const double _coverWidth = 280;
const double _coverHeight = 180;
const double _compactExtent = 72;
const Color _accent = WidgetbookPaletteFixtures.patternCoverAccent;
const CatchPatternCoverColors _colors = WidgetbookPaletteFixtures.patternCover;

Widget _mark({required bool compact}) => CatchIconTile(
  icon: CatchIcons.location,
  iconColor: _accent,
  backgroundColor: WidgetbookPaletteFixtures.patternCoverMarkFill,
  borderColor: WidgetbookPaletteFixtures.patternCoverMarkBorder,
  size: compact ? 42 : 62,
  iconSize: compact ? 23 : 32,
  radius: compact ? 16 : 22,
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPatternCover,
  path: '[Core primitives]/Media',
)
Widget catchPatternCoverContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchPatternCover',
    contractId: 'catch.pattern_cover',
    states: const ['pattern', 'with-mark', 'compact'],
    children: [
      const WidgetbookContractStateCard(
        label: 'pattern',
        child: SizedBox(
          width: _coverWidth,
          height: _coverHeight,
          child: CatchPatternCover(colors: _colors),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-mark',
        child: SizedBox(
          width: _coverWidth,
          height: _coverHeight,
          child: CatchPatternCover(
            colors: _colors,
            child: _mark(compact: false),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'compact',
        child: SizedBox.square(
          dimension: _compactExtent,
          child: CatchPatternCover(
            colors: _colors,
            child: _mark(compact: true),
          ),
        ),
      ),
    ],
  );
}
