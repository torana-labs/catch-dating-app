import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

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
        child: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Explore',
          navigation: CatchPageTabBar<int>.segmented(
            selected: 0,
            onChanged: (_) {},
            options: const [
              CatchOption(value: 0, label: 'Tonight'),
              CatchOption(value: 1, label: 'Week'),
              CatchOption(value: 2, label: 'Saved'),
            ],
          ),
        ),
      ),
      WidgetbookCatalogStateCard(
        label: 'nothing chosen yet',
        child: CatchPageTabBar<String>.segmented(
          selected: null,
          onChanged: (_) {},
          options: const [
            CatchOption(value: 'never', label: 'Never'),
            CatchOption(value: 'once', label: 'Once'),
            CatchOption(value: 'often', label: 'Often'),
            CatchOption(value: 'always', label: 'Always'),
          ],
        ),
      ),
      for (final (state, labels) in const [
        ('a long label takes a second line', ['Not checked in', 'Came']),
        (
          'words that would be cut stand one under another',
          ['Everyone', 'Not checked in', 'Came'],
        ),
        ('four stand two by two', ['Arriving', 'In', 'Waitlist', 'Asked']),
      ])
        WidgetbookCatalogStateCard(
          label: 'large text: $state',
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 2,
            maxScaleFactor: 2,
            child: CatchPageTabBar<int>.segmented(
              selected: 0,
              onChanged: (_) {},
              options: [
                for (final (i, label) in labels.indexed)
                  CatchOption(value: i, label: label),
              ],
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
  Widget bar(CatchTopBarAction button) => CatchTopBar(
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
  final next = CatchTopBarAction(label: 'Next', onPressed: widgetbookNoop);
  final departures = CatchTopBarAction(
    label: 'Departures',
    icon: CatchIcons.directions,
    compact: CatchTopBarActionMode.icon,
    onPressed: widgetbookNoop,
  );
  return WidgetbookCatalogFrame(
    title: 'CatchTopBar button',
    catalogId: 'core.widgets.catch_top_bar_button',
    children: [
      WidgetbookCatalogStateCard(
        label: 'compact phone / label',
        child: CatchRoot(size: CatchWindowSize.compact, child: bar(next)),
      ),
      WidgetbookCatalogStateCard(
        label: 'compact phone / icon mode',
        child: CatchRoot(size: CatchWindowSize.compact, child: bar(departures)),
      ),
      WidgetbookCatalogStateCard(
        label: 'medium window / label',
        child: CatchRoot(size: CatchWindowSize.medium, child: bar(departures)),
      ),
      WidgetbookCatalogStateCard(
        label: 'the current choice, with others behind it',
        child: CatchRoot(
          size: CatchWindowSize.compact,
          child: bar(
            const CatchTopBarAction(
              label: 'Indore',
              semanticsLabel: 'City, Indore',
              picks: true,
              onPressed: widgetbookNoop,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchTopBarBackAction,
  path: '[Core catalog]/Navigation',
)
Widget catchTopBarBackActionCatalogStates(BuildContext context) {
  return const WidgetbookCatalogFrame(
    title: 'CatchTopBarBackAction',
    catalogId: 'core.widgets.catch_top_bar_back_action',
    children: [
      WidgetbookCatalogStateCard(
        label: 'back',
        child: CatchTopBarBackAction(
          CatchTopBarBack(onPressed: widgetbookNoop),
        ),
      ),
      WidgetbookCatalogStateCard(
        label: 'close',
        child: CatchTopBarBackAction(
          CatchTopBarBack(close: true, onPressed: widgetbookNoop),
        ),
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
        label: "inside a bar / bare glyphs for the bar's capsule",
        child: CatchTopBarScope(child: actions()),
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
              icon: CatchIcons.edit,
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
