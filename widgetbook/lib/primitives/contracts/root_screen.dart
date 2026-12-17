import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Readable sliver width',
  type: CatchViewport,
  path: '[Core primitives]/Navigation',
)
Widget catchViewportSliverLaneContractStates(BuildContext context) {
  return const _RootScreenContractUseCase();
}

@widgetbook.UseCase(
  name: 'Controller-backed rail',
  type: CatchPageTabBar,
  path: '[Core primitives]/Navigation',
)
Widget catchPageTabBarControllerStates(BuildContext context) {
  return const _RootScreenContractUseCase();
}

class _RootScreenContractUseCase extends StatelessWidget {
  const _RootScreenContractUseCase();

  @override
  Widget build(BuildContext context) {
    return const WidgetbookContractFrame(
      title: 'Peer pages under a controlled rail',
      contractId: 'catch.screen_body',
      states: ['primary-rail', 'independent-page-scroll'],
      children: [
        WidgetbookContractStateCard(
          label: 'shared screen',
          child: AspectRatio(
            aspectRatio: 9 / 16,
            child: _RootScreenPrimaryRailContractDemo(),
          ),
        ),
      ],
    );
  }
}

class _RootScreenPrimaryRailContractDemo extends StatefulWidget {
  const _RootScreenPrimaryRailContractDemo();

  @override
  State<_RootScreenPrimaryRailContractDemo> createState() =>
      _RootScreenPrimaryRailContractDemoState();
}

class _RootScreenPrimaryRailContractDemoState
    extends State<_RootScreenPrimaryRailContractDemo>
    with SingleTickerProviderStateMixin {
  late final TabController _controller = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CatchScreen(
      topBar: const CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'Root workspace',
      ),
      bodyScrolls: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CatchPageTabBar<String>.controlled(
            controller: _controller,
            options: const [
              CatchOption(value: 'edit', label: 'Edit'),
              CatchOption(value: 'preview', label: 'Preview'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _controller,
              children: [
                for (final (key, text) in [
                  ('contract-tab-edit', 'Edit owns this scroll position.'),
                  (
                    'contract-tab-preview',
                    'Preview owns a separate scroll position.',
                  ),
                ])
                  CatchPageBody.screen(
                    key: PageStorageKey<String>(key),
                    child: Text(text),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
