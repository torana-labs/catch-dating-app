import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Text states',
  type: CatchButton,
  path: '[Core catalog]/Actions',
)
Widget catchTextButtonCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchButton.text',
    catalogId: 'core.widgets.catch_button',
    children: [
      WidgetbookCatalogStateCard(
        label: 'tones',
        child: WidgetbookContractWrap(
          children: [
            CatchButton.text(label: 'Retry', onPressed: widgetbookNoop),
            CatchButton.text(
              label: 'Cancel',
              tone: CatchButtonTone.neutral,
              onPressed: widgetbookNoop,
            ),
            CatchButton.text(
              label: 'Remove',
              tone: CatchButtonTone.danger,
              onPressed: widgetbookNoop,
            ),
            const CatchButton.text(label: 'Disabled', onPressed: null),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'App-bar placement',
  type: CatchPageTabBar,
  path: '[Core catalog]/Navigation',
)
Widget catchPageTabBarAppBarStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchPageTabBar',
    catalogId: 'catch.tab_rail',
    children: [
      WidgetbookCatalogStateCard(
        label: 'inside CatchTopBar',
        child: DefaultTabController(
          length: 3,
          child: Builder(
            builder: (context) => CatchTopBar(
              variant: CatchTopBarVariant.tool,
              title: 'Explore',
              navigation: CatchPageTabBar<int>.controlled(
                controller: DefaultTabController.of(context),
                options: const [
                  CatchOption(value: 0, label: 'Tonight'),
                  CatchOption(value: 1, label: 'Week'),
                  CatchOption(value: 2, label: 'Saved'),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Toolbar actions',
  type: CatchActionMenu,
  path: '[Core catalog]/Navigation',
)
Widget catchTopBarActionsCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchTopBar actions',
    catalogId: 'core.widgets.catch_top_bar_actions',
    children: [
      WidgetbookCatalogStateCard(
        label: 'icon / text / menu',
        child: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Event details',
          back: const CatchTopBarBack(onPressed: widgetbookNoop),
          action: const CatchTopBarAction(
            label: 'Done',
            onPressed: widgetbookNoop,
          ),
          actions: [
            CatchIconAction.toolbar(
              icon: CatchIcons.bookmark,
              tooltip: 'Save',
              onPressed: widgetbookNoop,
            ),
            CatchActionMenu<String>(
              tooltip: 'More',
              onSelected: widgetbookIgnoreString,
              items: const [
                CatchActionMenuItem(value: 'share', label: 'Share'),
                CatchActionMenuItem(value: 'report', label: 'Report'),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Button slot',
  type: CatchTopBar,
  path: '[Core catalog]/Navigation',
)
Widget catchTopBarButtonCatalogStates(BuildContext context) {
  Widget bar(CatchTopBarButton button) => CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: 'Lakeview Haveli',
    back: const CatchTopBarBack(close: true, onPressed: widgetbookNoop),
    button: button,
    actions: [
      CatchActionMenu<String>(
        tooltip: 'More',
        onSelected: widgetbookIgnoreString,
        items: const [CatchActionMenuItem(value: 'delete', label: 'Delete')],
      ),
    ],
  );
  final next = CatchTopBarButton(
    label: 'Next',
    icon: CatchIcons.forward,
    onPressed: widgetbookNoop,
  );
  final departures = CatchTopBarButton(
    label: 'Departures',
    icon: CatchIcons.directions,
    variant: CatchButtonVariant.secondary,
    compact: CatchTopBarButtonMode.icon,
    onPressed: widgetbookNoop,
  );
  return WidgetbookCatalogFrame(
    title: 'CatchTopBar button',
    catalogId: 'core.widgets.catch_top_bar_button',
    children: [
      WidgetbookCatalogStateCard(
        label: 'compact phone / medium button',
        child: CatchRoot(size: CatchWindowSize.compact, child: bar(next)),
      ),
      WidgetbookCatalogStateCard(
        label: 'compact phone / icon mode',
        child: CatchRoot(size: CatchWindowSize.compact, child: bar(departures)),
      ),
      WidgetbookCatalogStateCard(
        label: 'medium window / small button',
        child: CatchRoot(size: CatchWindowSize.medium, child: bar(departures)),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchTopBarScope,
  path: '[Core catalog]/Navigation',
)
Widget catchTopBarScopeCatalogStates(BuildContext context) {
  Widget actions() => WidgetbookContractWrap(
    children: [
      CatchIconAction.toolbar(
        icon: CatchIcons.share,
        tooltip: 'Share',
        onPressed: widgetbookNoop,
      ),
      CatchIconAction.icon(
        icon: CatchIcons.bookmark,
        tooltip: 'Save',
        onPressed: widgetbookNoop,
      ),
    ],
  );
  return WidgetbookCatalogFrame(
    title: 'CatchTopBarScope',
    catalogId: 'core.widgets.catch_top_bar_scope',
    children: [
      WidgetbookCatalogStateCard(
        label: 'outside a bar / bordered squares',
        child: actions(),
      ),
      WidgetbookCatalogStateCard(
        label: 'solid / bare glyphs',
        child: CatchTopBarScope(tone: CatchTopBarTone.solid, child: actions()),
      ),
      WidgetbookCatalogStateCard(
        label: 'media / translucent circles',
        child: ColoredBox(
          color: CatchTokens.of(context).tile,
          child: CatchTopBarScope(
            tone: CatchTopBarTone.media,
            child: actions(),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchIconAction,
  path: '[Core catalog]/Navigation',
)
Widget catchIconActionCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchIconAction.toolbar',
    catalogId: 'core.widgets.catch_icon_action',
    children: [
      WidgetbookCatalogStateCard(
        label: 'default / plain / disabled',
        child: WidgetbookContractWrap(
          children: [
            CatchIconAction.toolbar(
              icon: CatchIcons.bookmark,
              tooltip: 'Save',
              onPressed: widgetbookNoop,
            ),
            CatchIconAction(
              tooltip: 'Share',
              variant: CatchIconActionVariant.plain,
              onPressed: widgetbookNoop,
              child: Icon(CatchIcons.share, size: CatchIconSize.md),
            ),
            CatchIconAction.toolbar(
              icon: CatchIcons.more,
              tooltip: 'Disabled',
              onPressed: null,
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Toolbar text states',
  type: CatchButton,
  path: '[Core catalog]/Navigation',
)
Widget catchTopBarTextActionCatalogStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookCatalogFrame(
    title: 'CatchButton.text',
    catalogId: 'core.widgets.catch_button',
    children: [
      WidgetbookCatalogStateCard(
        label: 'primary / neutral / disabled',
        child: WidgetbookContractWrap(
          children: [
            CatchButton.text(label: 'Done', onPressed: widgetbookNoop),
            CatchButton.text(
              label: 'Skip',
              foregroundColor: t.ink2,
              onPressed: widgetbookNoop,
            ),
            const CatchButton.text(label: 'Disabled', onPressed: null),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchSliverHeader,
  path: '[Core catalog]/Navigation',
)
Widget catchSliverHeaderCatalogStates(BuildContext context) {
  final header = CatchSliverHeader(
    title: Padding(
      padding: const EdgeInsets.fromLTRB(
        CatchSpacing.screenPx,
        CatchSpacing.s4,
        CatchSpacing.screenPx,
        CatchSpacing.s3,
      ),
      child: Text(
        'Pinned search header',
        style: CatchTextStyles.headline(context),
      ),
    ),
    bottomHeight: CatchSliverHeader.compactSearchBottomHeight,
    bottom: Padding(
      padding: const EdgeInsets.fromLTRB(
        CatchSpacing.screenPx,
        CatchSliverHeader.searchControlTopPadding,
        CatchSpacing.screenPx,
        CatchSpacing.s2,
      ),
      child: CatchSearchField(
        copy: catchSearchFieldCopy(context.l10n),
        value: 'Dinner',
      ),
    ),
  );
  return WidgetbookCatalogFrame(
    title: 'CatchSliverHeader',
    catalogId: 'core.widgets.catch_sliver_header',
    children: [
      WidgetbookCatalogStateCard(
        label: 'scroll-away title / pinned bottom',
        child: SizedBox(
          height: WidgetbookPreviewLayout.sliverPreviewHeight,
          child: CustomScrollView(
            slivers: [
              ...header.buildSlivers(context),
              SliverList.builder(
                itemCount: 8,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CatchSpacing.screenPx,
                    vertical: CatchSpacing.s2,
                  ),
                  child: CatchSurface(child: CatchText('Result ${index + 1}')),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

Widget catchStepHeaderCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchStepHeader',
    catalogId: 'core.widgets.catch_step_header',
    children: [
      WidgetbookCatalogStateCard(
        label: 'header with progress',
        child: Column(
          children: [
            CatchStepHeader(
              stepLabelBuilder: catchStepHeaderLabelBuilder(context.l10n),
              compactStepLabelBuilder: catchStepHeaderCompactLabelBuilder(
                context.l10n,
              ),
              title: 'Event basics',
              subtitle: 'Set the foundation for guests.',
              kicker: 'Create event',
              step: 2,
              total: 5,
              onBack: widgetbookNoop,
            ),
          ],
        ),
      ),
    ],
  );
}

Widget catchTabDockCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchTabBar',
    catalogId: 'core.widgets.catch_tab_bar',
    children: const [
      WidgetbookCatalogStateCard(
        label: 'interactive bar',
        child: _TabBarDemo(),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchPageIndicator,
  path: '[Core catalog]/Navigation',
)
Widget catchPageDotsCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchPageIndicator',
    catalogId: 'core.widgets.catch_page_dots',
    children: [
      WidgetbookCatalogStateCard(
        label: 'selected positions',
        child: Column(
          children: [
            CatchPageIndicator(selectedIndex: 0, itemCount: 4),
            SizedBox(height: CatchSpacing.s3),
            CatchPageIndicator(selectedIndex: 2, itemCount: 4),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchIconTile,
  path: '[Core catalog]/Icon atoms',
)
Widget catchIconTileCatalogStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookCatalogFrame(
    title: 'CatchIconTile',
    catalogId: 'core.widgets.catch_icon_tile',
    children: [
      WidgetbookCatalogStateCard(
        label: 'default / tinted / compact',
        child: WidgetbookContractWrap(
          children: [
            CatchIconTile(icon: CatchIcons.event, iconColor: t.primary),
            CatchIconTile(
              icon: CatchIcons.locked,
              iconColor: t.danger,
              backgroundColor: t.primarySoft,
            ),
            CatchIconTile(
              icon: CatchIcons.spark,
              iconColor: t.ink,
              size: 32,
              iconSize: 16,
              radius: CatchRadius.sm,
            ),
          ],
        ),
      ),
    ],
  );
}

class _TabBarDemo extends StatefulWidget {
  const _TabBarDemo();

  @override
  State<_TabBarDemo> createState() => _TabBarDemoState();
}

class _TabBarDemoState extends State<_TabBarDemo> {
  var _active = 'home';

  @override
  Widget build(BuildContext context) {
    return CatchTabBar<String>(
      active: _active,
      onChanged: (value) => setState(() => _active = value),
      items: [
        CatchTabBarItem(
          id: 'home',
          icon: CatchIcons.home,
          activeIcon: CatchIcons.home,
          label: 'Home',
        ),
        CatchTabBarItem(
          id: 'explore',
          icon: CatchIcons.search,
          label: 'Explore',
          badgeCount: 3,
        ),
        CatchTabBarItem(
          id: 'chats',
          icon: CatchIcons.chat,
          label: 'Chats',
          badgeCount: 12,
        ),
      ],
    );
  }
}
