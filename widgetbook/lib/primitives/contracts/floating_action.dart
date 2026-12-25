import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

Widget _map({String label = 'Map'}) => CatchFloatingAction(
  label: label,
  icon: CatchIcons.map,
  onPressed: widgetbookNoop,
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchFloatingAction,
  path: '[Core primitives]/Actions',
)
Widget catchFloatingActionContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchFloatingAction',
      contractId: 'catch.floating_action',
      states: const ['default', 'dark', 'large-text', 'on-page'],
      children: [
        WidgetbookContractStateCard(label: 'default', child: _map()),
        WidgetbookContractStateCard(
          label: 'dark',
          child: CatchRoot(theme: CatchThemeMode.night, child: _map()),
        ),
        WidgetbookContractStateCard(
          label: 'large-text',
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 2,
            maxScaleFactor: 2,
            child: _map(label: 'Show on the map'),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'on-page',
          child: SizedBox(
            height: WidgetbookPreviewLayout.sliverPreviewHeight,
            child: CatchScreen(
              topBar: const CatchTopBar(
                variant: CatchTopBarVariant.tabHome,
                title: 'Explore',
              ),
              body: CatchPageBody.screen(
                child: CatchStack(
                  gap: CatchStackGap.g12,
                  children: [
                    for (final title in const [
                      'Pub quiz',
                      'Morning run',
                      'Supper table',
                      'Board games',
                      'Beach walk',
                      'Pottery evening',
                      'Book swap',
                    ])
                      CatchIndexRow(
                        title: title,
                        onTap: null,
                        end: const CatchRowEnd.none(),
                      ),
                  ],
                ),
              ),
              floatingAction: CatchFloatingAction(
                label: 'Map',
                icon: CatchIcons.map,
                onPressed: widgetbookNoop,
              ),
            ),
          ),
        ),
      ],
    );
