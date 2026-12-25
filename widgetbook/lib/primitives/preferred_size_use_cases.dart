import 'package:catch_test_support/workspace_pane.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Direct and nested scaled header reservation',
  type: CatchScaledPreferredSize,
  path: '[Core patterns]/Header sizing',
)
Widget scaledHeaderReservationStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Scaled header reservation',
      catalogId: 'catch.screen_body',
      children: [
        for (final scale in [1.0, 2.0]) ...[
          CatchText(
            scale == 1 ? 'Rail as header' : 'Rail as header at 200% text',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
          WidgetbookViewportFrame.device(
            size: const Size(
              WidgetbookPreviewLayout.standardContractWidth,
              WidgetbookPreviewLayout.preferredSizeStageHeight,
            ),
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: WorkspacePane(
                  title: CatchPageTabBar<String>(
                    selected: 'people',
                    options: const [
                      CatchOption(value: 'people', label: 'People'),
                      CatchOption(value: 'forms', label: 'Forms'),
                    ],
                    onChanged: (_) {},
                  ),
                  body: Align(
                    alignment: Alignment.topCenter,
                    child: ColoredBox(
                      color: CatchTokens.of(context).primarySoft,
                      child: SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.all(CatchSpacing.s4),
                          child: CatchText(
                            'Body starts here',
                            variant: CatchTextVariant.bodySmall,
                            tone: CatchTextTone.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
