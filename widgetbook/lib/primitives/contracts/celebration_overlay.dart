import 'dart:math' as math;

import 'package:catch_test_support/design_fixtures/widgetbook_palette_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const double _sceneWidth = 280;
const double _sceneHeight = 200;
const Color _accent = WidgetbookPaletteFixtures.celebrationAccent;

/// A ring of eight dots, six spokes and a scatter of particles around the
/// scene's upper center, laid out the way the reveal marquee does it.
List<CatchCelebrationMark> _marks(Size size) {
  final center = Offset(size.width / 2, size.height * 0.42);
  final radius = math.min(size.width, size.height) * 0.62;
  return [
    for (var index = 0; index < 8; index += 1)
      CatchCelebrationMark.dot(
        center:
            center +
            Offset.fromDirection(math.pi * 2 / 8 * index, radius * 0.66),
        extent: CatchSpacing.micro6,
        color: (index.isEven ? _accent : CatchTokens.editorialWhite).withValues(
          alpha: 0.6,
        ),
      ),
    for (var index = 0; index < 6; index += 1)
      CatchCelebrationMark.spoke(
        origin: center,
        angle: math.pi * 2 / 6 * index,
        length: radius * 0.7,
        width: CatchStroke.focusRing,
        color: _accent.withValues(alpha: 0.7),
      ),
    for (var index = 0; index < 10; index += 1)
      CatchCelebrationMark.dot(
        center:
            center +
            Offset.fromDirection(index * 2.4, radius * (0.3 + index * 0.05)),
        extent: CatchSpacing.micro3,
        color: CatchTokens.editorialWhite.withValues(alpha: 0.7),
      ),
  ];
}

Widget _scene(CatchCelebrationOverlay overlay) => SizedBox(
  width: _sceneWidth,
  height: _sceneHeight,
  child: ColoredBox(
    color: WidgetbookPaletteFixtures.celebrationBackdrop,
    child: overlay,
  ),
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchCelebrationOverlay,
  path: '[Core primitives]/Motion',
)
Widget catchCelebrationOverlayContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchCelebrationOverlay',
    contractId: 'catch.celebration_overlay',
    states: const ['empty', 'building', 'flash'],
    children: [
      WidgetbookContractStateCard(
        label: 'empty',
        child: _scene(
          CatchCelebrationOverlay(
            semanticLabel: 'Shared reveal',
            marksBuilder: (_) => const [],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'building',
        child: _scene(
          const CatchCelebrationOverlay(
            semanticLabel: 'Shared reveal',
            vignette: 0.5,
            marksBuilder: _marks,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'flash',
        child: _scene(
          const CatchCelebrationOverlay(
            semanticLabel: 'Shared reveal',
            vignette: 0.3,
            flash: 0.6,
            marksBuilder: _marks,
          ),
        ),
      ),
    ],
  );
}
