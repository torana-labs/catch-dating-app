import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/contract_preview.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Wordmark',
  type: FoundationBrandTokens,
  path: '[Foundation tokens]/Core',
)
Widget foundationBrandTokens(BuildContext context) {
  return const FoundationBrandTokens();
}

class FoundationBrandTokens extends StatelessWidget {
  const FoundationBrandTokens({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetbookContractFrame.foundation(
      title: 'Wordmark',
      contractId: 'foundation.brand',
      states: const ['outline', 'light', 'dark'],
      children: const [
        WidgetbookFoundationSpecSection(
          title: 'Drawn wordmark',
          child: _WordmarkGrid(),
        ),
      ],
    );
  }
}

class _WordmarkGrid extends StatelessWidget {
  const _WordmarkGrid();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: CatchSpacing.s4,
      runSpacing: CatchSpacing.s4,
      children: const [
        _WordmarkTile(
          label: 'Plain',
          child: CatchWordmark(label: 'Lantern', fontSize: 40),
        ),
        _WordmarkTile(
          label: 'Host',
          child: CatchWordmark(label: 'Lantern', subBrand: 'Host'),
        ),
        _WordmarkTile(
          label: 'Dark',
          dark: true,
          child: CatchWordmark(label: 'Lantern', fontSize: 40),
        ),
      ],
    );
  }
}

class _WordmarkTile extends StatelessWidget {
  const _WordmarkTile({
    required this.label,
    required this.child,
    this.dark = false,
  });

  final String label;
  final Widget child;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final theme = dark ? AppTheme.dark : Theme.of(context);
    return Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          final t = CatchTokens.of(context);
          return SizedBox(
            width: WidgetbookPreviewLayout.foundationWordmarkTileWidth,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: dark ? t.bg : t.surface,
                border: Border.all(color: t.line),
                borderRadius: BorderRadius.circular(CatchRadius.md),
              ),
              child: Padding(
                padding: CatchInsets.content,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height:
                          WidgetbookPreviewLayout.foundationWordmarkStageHeight,
                      child: Align(child: child),
                    ),
                    gapH10,
                    Text(label, style: CatchTextStyles.statusLabel(context)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
