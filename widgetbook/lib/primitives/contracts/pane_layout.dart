import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// An internal member of the screen frame: exported to no page.
// ignore: implementation_imports
import 'package:catch_ui/src/patterns/catch_pane_edge_viewport.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPaneLayout,
  path: '[Core patterns]/Viewport',
)
Widget catchPaneLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchPaneLayout',
      contractId: 'catch.pane_layout',
      states: const [
        'list-detail',
        'feed',
        'editor',
        'editor-steps',
        'operations',
        'unsplit',
        'detail-open',
      ],
      children: [
        for (final (label, pattern, width, open, panes) in const [
          (
            'list-detail',
            CatchPaneLayoutMode.listDetail,
            WidgetbookShellLayout.wideBar,
            false,
            2,
          ),
          (
            'feed',
            CatchPaneLayoutMode.feed,
            WidgetbookShellLayout.laptop,
            false,
            2,
          ),
          (
            'editor',
            CatchPaneLayoutMode.editor,
            WidgetbookShellLayout.laptop,
            false,
            2,
          ),
          (
            'editor-steps',
            CatchPaneLayoutMode.editor,
            WidgetbookShellLayout.wideDesktop,
            false,
            3,
          ),
          (
            'operations',
            CatchPaneLayoutMode.operations,
            WidgetbookShellLayout.wideDesktop,
            false,
            2,
          ),
          (
            'unsplit',
            CatchPaneLayoutMode.listDetail,
            WidgetbookShellLayout.narrow,
            false,
            2,
          ),
          (
            'detail-open',
            CatchPaneLayoutMode.listDetail,
            WidgetbookShellLayout.narrow,
            true,
            2,
          ),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: WidgetbookShellWindow(
              width: width,
              height: WidgetbookShellLayout.paneHeight,
              sizeClass: CatchWindowSize.expanded,
              child: CatchPaneLayout(
                pattern: pattern,
                detailOpen: open,
                children: [
                  for (var index = 0; index < panes; index++)
                    _Pane(label: const ['Main', 'Second pane', 'Steps'][index]),
                ],
              ),
            ),
          ),
      ],
    );

class _Pane extends StatelessWidget {
  const _Pane({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => CatchSurface(
    child: SizedBox(
      height: CatchSpacing.s16,
      child: CatchText(label, variant: CatchTextVariant.bodyMeta),
    ),
  );
}

Widget _paneWindow({required bool detail}) => WidgetbookShellWindow(
  width: WidgetbookShellLayout.laptop,
  height: WidgetbookShellLayout.screenHeight,
  sizeClass: CatchWindowSize.expanded,
  child: CatchScreen.fixed(
    topBar: const CatchTopBar(
      variant: CatchTopBarVariant.tabHome,
      title: 'People',
    ),
    body: CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      children: [
        for (final words in ['The list', if (detail) 'One person'])
          CatchPane(child: CatchPageBody.sections([CatchText(words)])),
      ],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPaneEdgeViewport,
  path: '[Core patterns]/Viewport',
)
Widget catchPaneEdgeViewportContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchPaneEdgeViewport',
      contractId: 'catch.screen.pane_edge',
      states: const ['list-beside-detail', 'one-pane'],
      children: [
        WidgetbookContractStateCard(
          label: 'list-beside-detail',
          description: 'The title starts where the words of the list do.',
          child: _paneWindow(detail: true),
        ),
        WidgetbookContractStateCard(
          label: 'one-pane',
          child: _paneWindow(detail: false),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPaneEdgeScope,
  path: '[Core patterns]/Viewport',
)
Widget catchPaneEdgeScopeContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchPaneEdgeScope',
      contractId: 'catch.screen.pane_edge_scope',
      states: const ['list-beside-detail', 'one-pane'],
      children: [
        WidgetbookContractStateCard(
          label: 'list-beside-detail',
          description: 'The title starts where the words of the list do.',
          child: _paneWindow(detail: true),
        ),
        WidgetbookContractStateCard(
          label: 'one-pane',
          child: _paneWindow(detail: false),
        ),
      ],
    );
