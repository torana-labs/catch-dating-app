import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// The pages' words are internal; CatchPageTabBar.pages draws them.
// ignore: implementation_imports
import 'package:catch_ui/src/components/catch_page_rail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

const _settingsOptions = [
  CatchOption(value: 'edit', label: 'Edit'),
  CatchOption(value: 'preview', label: 'Preview'),
];

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPageTabBar,
  path: '[Core primitives]/Selection',
)
Widget catchPageTabBarContractStates(BuildContext context) {
  const hostOptions = [
    CatchOption(value: 'organizer', label: 'Organizer'),
    CatchOption(value: 'edit', label: 'Edit'),
    CatchOption(value: 'insights', label: 'Insights'),
    CatchOption(value: 'preview', label: 'Preview'),
  ];

  return WidgetbookContractFrame(
    title: 'CatchPageTabBar',
    contractId: 'catch.tab_rail',
    states: const ['two-option', 'four-option', 'selected-middle'],
    children: [
      WidgetbookContractStateCard(
        label: 'two-option',
        child: WidgetbookContractFieldWidth(
          child: CatchPageTabBar<String>.segmented(
            selected: 'edit',
            onChanged: widgetbookIgnoreString,
            options: _settingsOptions,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'four-option',
        child: WidgetbookContractFieldWidth(
          child: CatchPageTabBar<String>.segmented(
            selected: 'organizer',
            onChanged: widgetbookIgnoreString,
            options: hostOptions,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selected-middle',
        child: WidgetbookContractFieldWidth(
          child: CatchPageTabBar<String>.segmented(
            selected: 'insights',
            onChanged: widgetbookIgnoreString,
            options: hostOptions,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPageRail,
  path: '[Core primitives]/Selection',
)
Widget catchPageRailContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchPageTabBar.pages',
      contractId: 'catch.tab_rail.pages',
      states: const ['pages', 'pages-counts', 'pages-scroll', 'pages-swiped'],
      children: [
        for (final (label, selected, options, position) in const [
          ('pages', 'preview', _settingsOptions, null),
          (
            'pages-counts',
            'upcoming',
            [
              CatchOption(value: 'upcoming', label: 'Upcoming', count: 4),
              CatchOption(value: 'past', label: 'Past', count: 12),
            ],
            null,
          ),
          (
            'pages-scroll',
            'rooms',
            [
              CatchOption(value: 'overview', label: 'Overview'),
              CatchOption(value: 'guests', label: 'Guests'),
              CatchOption(value: 'functions', label: 'Functions'),
              CatchOption(value: 'travel', label: 'Travel'),
              CatchOption(value: 'rooms', label: 'Rooms'),
              CatchOption(value: 'messages', label: 'Messages'),
            ],
            null,
          ),
          (
            'pages-swiped',
            'edit',
            _settingsOptions,
            AlwaysStoppedAnimation<double>(0.5),
          ),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: WidgetbookContractFieldWidth(
              child: CatchPageTabBar<String>.pages(
                selected: selected,
                onChanged: widgetbookIgnoreString,
                position: position,
                options: options,
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTabBar,
  path: '[Core primitives]/Navigation',
)
Widget catchTabDockContractStates(BuildContext context) {
  var transitionActive = 'clubs';
  return WidgetbookContractFrame(
    title: 'CatchTabBar',
    contractId: 'catch.tab_bar',
    states: const [
      'selected',
      'unselected',
      'with-active-icon',
      'with-badge',
      'disabled-readonly',
      'safe-area',
      'text-scale',
      'reduced-motion',
      'with-four-tabs',
      'first-selected',
      'last-selected',
      'selection-transition',
      'contact-preview',
      'press-and-slide',
      'pointer-focus',
      'long-press-secondary-action',
      'rail',
      'sidebar',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'selected',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: widgetbookContractTabItems,
            active: 'explore',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'unselected',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: widgetbookContractTabItems,
            active: 'clubs',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-active-icon',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: widgetbookContractTabItems,
            active: 'matches',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-badge',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: widgetbookContractTabItems,
            active: 'matches',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled-readonly',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: widgetbookContractTabItems,
            active: 'explore',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'safe-area',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: widgetbookContractTabItems,
            active: 'clubs',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'text-scale',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: CatchTabBar<String>(
              items: widgetbookContractTabItems,
              active: 'explore',
              onChanged: widgetbookIgnoreString,
            ),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'reduced-motion',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: CatchTabBar<String>(
              items: widgetbookContractTabItems,
              active: 'explore',
              onChanged: widgetbookIgnoreString,
            ),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-four-tabs',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: _contractFourTabBarItems,
            active: 'explore',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'first-selected',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: _contractFourTabBarItems,
            active: _contractFourTabBarItems.first.id,
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'last-selected',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: _contractFourTabBarItems,
            active: _contractFourTabBarItems.last.id,
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label:
            'selection-transition · contact-preview · press-and-slide · pointer-focus',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: StatefulBuilder(
            builder: (context, setState) => CatchTabBar<String>(
              items: _contractFourTabBarItems,
              active: transitionActive,
              onChanged: (next) => setState(() => transitionActive = next),
            ),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'long-press-secondary-action',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTabBar<String>(
            items: [
              ...widgetbookContractTabItems,
              CatchTabBarItem<String>(
                id: 'organizer',
                icon: CatchIcons.person,
                activeIcon: CatchIcons.person,
                label: 'Organizer',
                onLongPress: widgetbookNoop,
                semanticHint: 'Hold to switch organizer',
              ),
            ],
            active: 'explore',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      for (final (label, description, width, sizeClass) in const [
        (
          'rail',
          'From 600 px: the identity compact in the header row, the action as a square, a rule between sections.',
          WidgetbookShellLayout.tablet,
          CatchWindowSize.medium,
        ),
        (
          'sidebar',
          'From 840 px: the identity, a full-width action, section headings, counts and the signed-in footer.',
          WidgetbookShellLayout.desktop,
          CatchWindowSize.expanded,
        ),
      ])
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: width,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: sizeClass,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: widgetbookShellNavigation(active: 'people'),
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTabBarIdentity,
  path: '[Core primitives]/Navigation',
)
Widget catchTabBarIdentityContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchTabBarIdentity',
    contractId: 'catch.tab_bar.identity',
    states: const ['full', 'compact', 'note', 'switcher'],
    children: [
      for (final (label, width, identity) in const [
        (
          'full',
          WidgetbookShellLayout.sidebarSlot,
          CatchTabBarIdentity(name: 'Meher Rao'),
        ),
        (
          'compact',
          WidgetbookShellLayout.railSlot,
          CatchTabBarIdentity(name: 'Lantern Lane Social'),
        ),
        (
          'note',
          WidgetbookShellLayout.sidebarSlot,
          CatchTabBarIdentity(name: 'Meher Rao', note: 'Settings'),
        ),
        (
          'switcher',
          WidgetbookShellLayout.sidebarSlot,
          CatchTabBarIdentity(
            name: 'Lantern Lane Social',
            note: 'Switch organiser',
            switcher: true,
          ),
        ),
      ])
        WidgetbookContractStateCard(
          label: label,
          child: WidgetbookShellWindow(
            width: width,
            sizeClass: CatchWindowSize.expanded,
            child: Material(type: MaterialType.transparency, child: identity),
          ),
        ),
    ],
  );
}

final _contractFourTabBarItems = [
  CatchTabBarItem<String>(
    id: 'home',
    icon: CatchIcons.home,
    activeIcon: CatchIcons.home,
    label: 'Home',
  ),
  ...widgetbookContractTabItems,
];
