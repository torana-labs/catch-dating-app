import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/contract_preview.dart';
import 'color_samples.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Color roles',
  type: FoundationColorTokens,
  path: '[Foundation tokens]/Core',
)
Widget foundationColorRoles(BuildContext context) {
  return const FoundationColorTokens();
}

class FoundationColorTokens extends StatelessWidget {
  const FoundationColorTokens({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetbookContractFrame.foundation(
      title: 'Color roles',
      contractId: 'foundation.color',
      states: const ['light', 'dark', 'activity-pigments'],
      children: [
        WidgetbookFoundationDualThemeSection(
          title: 'Semantic roles',
          builder: (context) {
            final t = CatchTokens.of(context);
            return WidgetbookFoundationColorGrid(
              colors: [
                WidgetbookFoundationColorSpec('bg', t.bg),
                WidgetbookFoundationColorSpec('surface', t.surface),
                WidgetbookFoundationColorSpec('raised', t.raised),
                WidgetbookFoundationColorSpec('overlay', t.overlay),
                WidgetbookFoundationColorSpec('ink', t.ink),
                WidgetbookFoundationColorSpec('ink2', t.ink2),
                WidgetbookFoundationColorSpec('ink3', t.ink3),
                WidgetbookFoundationColorSpec('line', t.line),
                WidgetbookFoundationColorSpec('line2', t.line2),
                WidgetbookFoundationColorSpec('primary', t.primary),
                WidgetbookFoundationColorSpec('primaryInk', t.primaryInk),
                WidgetbookFoundationColorSpec('primarySoft', t.primarySoft),
                WidgetbookFoundationColorSpec('success', t.success),
                WidgetbookFoundationColorSpec('warning', t.warning),
                WidgetbookFoundationColorSpec('danger', t.danger),
                WidgetbookFoundationColorSpec('gold', t.gold),
              ],
            );
          },
        ),
        WidgetbookFoundationSpecSection(
          title: 'Activity pigments',
          child: _ActivityPigmentGrid(
            kinds: ActivityPalette.activityOrder,
            brightness: Theme.of(context).brightness,
          ),
        ),
      ],
    );
  }
}

class _ActivityPigmentGrid extends StatelessWidget {
  const _ActivityPigmentGrid({required this.kinds, required this.brightness});

  final List<ActivityKind> kinds;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final palette = ActivityPalette.forBrightness(brightness);
    return Wrap(
      spacing: CatchSpacing.s3,
      runSpacing: CatchSpacing.s3,
      children: [
        for (final kind in kinds)
          _ActivityColorTile(kind: kind, swatch: palette.forKind(kind)),
      ],
    );
  }
}

class _ActivityColorTile extends StatelessWidget {
  const _ActivityColorTile({required this.kind, required this.swatch});

  final ActivityKind kind;
  final ActivitySwatch swatch;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return SizedBox(
      width: WidgetbookPreviewLayout.foundationActivityTileWidth,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: swatch.soft,
          border: Border.all(color: swatch.deep.withValues(alpha: 0.22)),
          borderRadius: BorderRadius.circular(CatchRadius.md),
        ),
        child: Padding(
          padding: CatchInsets.contentDense,
          child: Row(
            children: [
              Icon(
                ActivityPalette.glyphs[kind],
                color: swatch.deep,
                size: CatchIconSize.md,
              ),
              gapW10,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind.label,
                      style: CatchTextStyles.statusLabel(context),
                    ),
                    const SizedBox(height: CatchSpacing.micro2),
                    Text(
                      widgetbookFoundationColorHex(swatch.accent),
                      style: CatchTextStyles.monoLabelS(context, color: t.ink2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
