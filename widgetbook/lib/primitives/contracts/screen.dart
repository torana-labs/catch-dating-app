// Corpus annotations name the frame's internal owners; every specimen is
// built with the public CatchScreen, which renders them.
// ignore_for_file: implementation_imports

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// Internal types identify the rendered owner for corpus coverage only.
import 'package:catch_ui/src/components/catch_top_bar_capsule_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_fade_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_title_transition.dart';
import 'package:catch_ui/src/patterns/catch_reading_lane_layout.dart';
import 'package:catch_ui/src/patterns/catch_screen_body_viewport.dart';
import 'package:catch_ui/src/patterns/catch_shell_bar_inset.dart';
import 'package:catch_ui/src/patterns/catch_sliver_page_body.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

/// Rows of guests: enough body to scroll.
class _Guests extends StatelessWidget {
  const _Guests({this.hero = false});

  final bool hero;

  @override
  Widget build(BuildContext context) => CatchStack(
    gap: CatchStackGap.g12,
    children: [
      if (hero)
        const CatchSurface(
          block: CatchSurfaceBlock.band,
          color: CatchSurfaceColor.run,
          child: SizedBox(
            height: WidgetbookPreviewLayout.heroBandStandInHeight,
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s5),
        child: CatchStack(
          gap: CatchStackGap.g12,
          children: [
            for (final name in const [
              'Aarav Mehta',
              'Diya Kapoor',
              'Kabir Singh',
              'Meera Iyer',
              'Rohan Das',
              'Sana Khan',
              'Tara Nair',
            ])
              CatchSurface(
                child: CatchText(name, variant: CatchTextVariant.titleRow),
              ),
          ],
        ),
      ),
    ],
  );
}

/// A screen whose page starts scrolled, as after a restore.
class _ScrolledScreen extends StatefulWidget {
  const _ScrolledScreen({
    this.titleCard,
    this.offset = 96,
    this.body = const _Guests(),
    this.topBar,
  });

  final CatchTitleCard? titleCard;
  final double offset;
  final Widget body;
  final CatchTopBar? topBar;

  @override
  State<_ScrolledScreen> createState() => _ScrolledScreenState();
}

class _ScrolledScreenState extends State<_ScrolledScreen> {
  late final _controller = ScrollController(initialScrollOffset: widget.offset);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
    controller: _controller,
    child: CatchScreen(
      topBar: widget.topBar ?? (widget.titleCard == null ? _tool : _carded),
      titleCard: widget.titleCard,
      body: widget.body,
    ),
  );
}

const _tool = CatchTopBar(
  variant: CatchTopBarVariant.tool,
  kicker: 'Thursday social run',
  title: 'Guests',
);

/// A tab's bar: one see-through strip.
const _tab = CatchTopBar(variant: CatchTopBarVariant.tabHome, title: 'People');

/// A pushed page's bar: pieces that float.
const _pieces = CatchTopBar(
  variant: CatchTopBarVariant.tool,
  title: 'Guests',
  status: '26 of 40 places taken',
  back: CatchTopBarBack(),
);

/// The bar of a page with a title card: its status is what the small bar keeps.
const _carded = CatchTopBar(
  variant: CatchTopBarVariant.tool,
  kicker: 'Thursday social run',
  title: 'Guests',
  status: '26 of 40 places taken',
);

CatchTitleCard _statusCard() => CatchTitleCard(
  meta: const CatchBadge(label: 'Open'),
  line: 'Guests can join until Thursday at 5 pm.',
  actions: [
    CatchButton(label: 'Share', onPressed: () {}),
    CatchButton(
      label: 'Edit',
      variant: CatchButtonVariant.secondary,
      onPressed: () {},
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchScreen,
  path: '[Core patterns]/Viewport',
)
Widget catchScreenContractStates(BuildContext context) {
  final states = <(String, String, Widget)>[
    (
      'rest',
      'The page at its top: the title is large, on the bar\'s own line.',
      const CatchScreen(topBar: _tool, body: _Guests()),
    ),
    (
      'scrolled',
      'The title has shrunk into a see-through bar the page scrolls under.',
      const _ScrolledScreen(),
    ),
    (
      'title-card',
      'A page with something to report starts with its title card.',
      CatchScreen(
        topBar: _carded,
        titleCard: _statusCard(),
        body: const _Guests(),
      ),
    ),
    (
      'subject',
      'A subject top bar over the hero, its titles hidden.',
      CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.subject,
          title: 'Harbor Social',
          back: CatchTopBarBack(onPressed: () {}),
        ),
        body: const _Guests(hero: true),
      ),
    ),
    (
      'with-dock',
      'The page runs under the dock and fades out above its buttons.',
      CatchScreen(
        topBar: _tool,
        body: const _Guests(),
        dock: CatchDock(
          primary: CatchDockAction(label: 'Message guests', onPressed: () {}),
        ),
      ),
    ),
    (
      'in-shell',
      'Inside a phone shell, above the bottom bar.',
      CatchAppShell(
        navigation: widgetbookShellNavigation(active: 'people'),
        child: const CatchScreen(topBar: _tool, body: _Guests()),
      ),
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchScreen',
    contractId: 'catch.screen',
    states: const [
      'rest',
      'scrolled',
      'title-card',
      'subject',
      'with-dock',
      'in-shell',
    ],
    children: [
      for (final (label, description, screen) in states)
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: WidgetbookShellLayout.phone,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: CatchWindowSize.compact,
            child: screen,
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchScreenScope,
  path: '[Core patterns]/Viewport',
)
Widget catchScreenScopeContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchScreenScope',
    contractId: 'catch.screen.scope',
    states: const ['rest', 'scrolled'],
    children: [
      for (final scrolled in const [false, true])
        WidgetbookContractStateCard(
          label: scrolled ? 'scrolled' : 'rest',
          description: 'What a top bar reads from the screen.',
          child: WidgetbookShellWindow(
            width: WidgetbookShellLayout.phone,
            sizeClass: CatchWindowSize.compact,
            child: CatchScreenScope(
              data: CatchScreenScopeData(scrolled: scrolled),
              child: _tool,
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchScreenBodyViewport,
  path: '[Core patterns]/Viewport',
)
Widget catchScreenBodyViewportContractStates(BuildContext context) {
  final states = <(String, String, Widget)>[
    (
      'short-content',
      'Held open to the visible height, so a sole empty state centers.',
      const CatchScreen(
        topBar: _tool,
        body: Center(
          child: CatchText('No guests yet', variant: CatchTextVariant.titleRow),
        ),
      ),
    ),
    (
      'overflowing-content',
      'Scrolls, and ends above the shell\'s bottom bar.',
      CatchAppShell(
        navigation: widgetbookShellNavigation(active: 'people'),
        child: const CatchScreen(topBar: _tool, body: _Guests()),
      ),
    ),
    (
      'fill',
      'Laid out at least as tall as the frame: the action sits at the bottom.',
      CatchScreen(
        topBar: _tool,
        fill: true,
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CatchText(
                'Message every guest',
                variant: CatchTextVariant.titleRow,
              ),
              const Spacer(),
              CatchButton(label: 'Continue', onPressed: () {}),
            ],
          ),
        ),
      ),
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchScreenBodyViewport',
    contractId: 'catch.screen.body_viewport',
    states: const ['short-content', 'overflowing-content', 'fill'],
    children: [
      for (final (label, description, screen) in states)
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: WidgetbookShellLayout.phone,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: CatchWindowSize.compact,
            child: screen,
          ),
        ),
    ],
  );
}

/// A wide window whose page keeps to [lane], with the card and the button that
/// follow it.
Widget _laneWindow(CatchPageBodySize lane) => WidgetbookShellWindow(
  width: WidgetbookShellLayout.laptop,
  height: WidgetbookShellLayout.screenHeight,
  sizeClass: CatchWindowSize.expanded,
  child: CatchScreen(
    topBar: _tool,
    titleCard: const CatchTitleCard(line: '24 guests'),
    dock: const CatchDock(
      primary: CatchDockAction(label: 'Save', onPressed: widgetbookNoop),
    ),
    body: CatchPageBody.sections(const [
      CatchText('The card, the page and the button stand in one column.'),
    ], lane: lane),
  ),
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchReadingLaneLayout,
  path: '[Core patterns]/Viewport',
)
Widget catchReadingLaneLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchReadingLaneLayout',
      contractId: 'catch.screen.reading_lane',
      states: const ['page-in-the-lane', 'page-at-full-width'],
      children: [
        WidgetbookContractStateCard(
          label: 'page-in-the-lane',
          child: _laneWindow(CatchPageBodySize.reading),
        ),
        WidgetbookContractStateCard(
          label: 'page-at-full-width',
          child: _laneWindow(CatchPageBodySize.full),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchReadingLaneScope,
  path: '[Core patterns]/Viewport',
)
Widget catchReadingLaneScopeContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchReadingLaneScope',
      contractId: 'catch.screen.reading_lane_scope',
      states: const ['in-the-lane', 'full-width'],
      children: [
        WidgetbookContractStateCard(
          label: 'in-the-lane',
          description: 'The page reads in the lane, so its card follows.',
          child: _laneWindow(CatchPageBodySize.reading),
        ),
        WidgetbookContractStateCard(
          label: 'full-width',
          description: 'The page takes the whole width, and so does its card.',
          child: _laneWindow(CatchPageBodySize.full),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchScreenBodyInset,
  path: '[Core patterns]/Viewport',
)
Widget catchScreenBodyInsetContractStates(BuildContext context) {
  final states = <(String, String, Widget)>[
    (
      'shell-bar',
      'In a shell with no dock: the body ends above the bar.',
      CatchAppShell(
        navigation: widgetbookShellNavigation(active: 'people'),
        child: const CatchScreen(topBar: _tool, body: _Guests()),
      ),
    ),
    (
      'dock',
      'Under a dock: the body ends above the dock, its fade and the bar.',
      CatchAppShell(
        navigation: widgetbookShellNavigation(active: 'people'),
        child: CatchScreen(
          topBar: _tool,
          body: const _Guests(),
          dock: CatchDock(
            primary: CatchDockAction(label: 'Message guests', onPressed: () {}),
          ),
        ),
      ),
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchScreenBodyInset',
    contractId: 'catch.screen.body_inset',
    states: const ['shell-bar', 'dock'],
    children: [
      for (final (label, description, screen) in states)
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: WidgetbookShellLayout.phone,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: CatchWindowSize.compact,
            child: screen,
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchShellBarInset,
  path: '[Core patterns]/Viewport',
)
Widget catchShellBarInsetContractStates(BuildContext context) {
  const page = CatchScreen(topBar: _tool, body: _Guests());
  final states = <(String, String, Widget)>[
    (
      'shell-bar',
      'The bar is there: the page ends above it.',
      CatchAppShell(
        navigation: widgetbookShellNavigation(active: 'people'),
        child: page,
      ),
    ),
    (
      'kept',
      'The bar stepped aside for a page over this one: nothing here moves.',
      Builder(
        builder: (context) => CatchShellScope(
          data: CatchShellScopeData(
            navigationPlacement: CatchTabBarPlacement.bottom,
            yieldedExtent: CatchTabBar.bottomExtentOf(context),
          ),
          child: page,
        ),
      ),
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchShellBarInset',
    contractId: 'catch.screen.shell_bar_inset',
    states: const ['shell-bar', 'kept'],
    children: [
      for (final (label, description, screen) in states)
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: WidgetbookShellLayout.phone,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: CatchWindowSize.compact,
            child: screen,
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTitleCard,
  path: '[Core patterns]/Viewport',
)
Widget catchTitleCardContractStates(BuildContext context) {
  final states = <(String, String, CatchWindowSize, Widget)>[
    (
      'status',
      'Where the subject stands, what happens next and the main action.',
      CatchWindowSize.compact,
      CatchScreen(
        topBar: _carded,
        titleCard: _statusCard(),
        body: const _Guests(),
      ),
    ),
    (
      'figure',
      'The number the page is about.',
      CatchWindowSize.compact,
      const CatchScreen(
        topBar: _carded,
        titleCard: CatchTitleCard(
          figure: CatchTitleCardFigure(value: '26', label: 'Coming so far'),
        ),
        body: _Guests(),
      ),
    ),
    (
      'scrolled',
      'The bar takes the title, with its status under it.',
      CatchWindowSize.compact,
      _ScrolledScreen(titleCard: _statusCard()),
    ),
    (
      'wide',
      'The bar keeps the title; the card shows the rest.',
      CatchWindowSize.medium,
      CatchScreen(
        topBar: _carded,
        titleCard: _statusCard(),
        body: const _Guests(),
      ),
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchTitleCard',
    contractId: 'catch.screen.title_card',
    states: const ['status', 'figure', 'scrolled', 'wide'],
    children: [
      for (final (label, description, size, screen) in states)
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: size == CatchWindowSize.compact
                ? WidgetbookShellLayout.phone
                : WidgetbookShellLayout.wideBar,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: size,
            child: screen,
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchScreenTitleMarker,
  path: '[Core patterns]/Viewport',
)
Widget catchScreenHeadingContractStates(BuildContext context) {
  const body = CatchStack(
    gap: CatchStackGap.g12,
    children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: CatchSpacing.s5),
        child: CatchScreenTitleMarker(
          child: CatchText('Guests', variant: CatchTextVariant.pageTitle),
        ),
      ),
      _Guests(),
    ],
  );
  return WidgetbookContractFrame(
    title: 'CatchScreenTitleMarker',
    contractId: 'catch.screen.title_marker',
    states: const ['rest', 'scrolled'],
    children: [
      for (final (label, description, offset) in const [
        ('rest', 'The page says its title; the bar does not.', 0.0),
        ('scrolled', 'The heading has gone, so the bar says it.', 96.0),
      ])
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: WidgetbookShellLayout.phone,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: CatchWindowSize.compact,
            child: _ScrolledScreen(offset: offset, body: body),
          ),
        ),
    ],
  );
}

/// One page at its top and once it has scrolled, for the parts of a title that
/// moves into its bar.
Widget _titleMotion(
  String contractId, {
  required String rest,
  required String scrolled,
  CatchTitleCard? titleCard,
  CatchTopBar? topBar,
}) => WidgetbookContractFrame(
  title: contractId,
  contractId: contractId,
  states: const ['rest', 'scrolled'],
  children: [
    for (final (label, description, offset) in [
      ('rest', rest, 0.0),
      ('scrolled', scrolled, 96.0),
    ])
      WidgetbookContractStateCard(
        label: label,
        description: description,
        child: WidgetbookShellWindow(
          width: WidgetbookShellLayout.phone,
          height: WidgetbookShellLayout.screenHeight,
          sizeClass: CatchWindowSize.compact,
          child: _ScrolledScreen(
            titleCard: titleCard,
            topBar: topBar,
            offset: offset,
          ),
        ),
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTopBarTitleTransition,
  path: '[Core primitives]/Navigation',
)
Widget catchTopBarLargeTitleContractStates(BuildContext context) =>
    _titleMotion(
      'catch.top_bar.title_transition',
      rest: 'Drawn large from its start edge.',
      scrolled: 'At the bar title\'s own size.',
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTopBarLineTransition,
  path: '[Core primitives]/Navigation',
)
Widget catchTopBarTitleNeighborContractStates(BuildContext context) =>
    _titleMotion(
      'catch.top_bar.line_transition',
      rest: 'The context line stands clear of the large title.',
      scrolled: 'The two lines sit together.',
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTopBarRevealTransition,
  path: '[Core primitives]/Navigation',
)
Widget catchTopBarTitleRevealContractStates(BuildContext context) =>
    _titleMotion(
      'catch.top_bar.reveal_transition',
      rest: 'The card says the title, so the bar does not.',
      scrolled: 'The card has gone, so the bar says it.',
      titleCard: _statusCard(),
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTopBarSurface,
  path: '[Core primitives]/Navigation',
)
Widget catchTopBarGroundContractStates(BuildContext context) => _titleMotion(
  'catch.top_bar.surface',
  rest: 'Nothing under the bar.',
  scrolled: 'A see-through strip of the page\'s ground, with a hairline.',
  topBar: _tab,
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTopBarCapsuleSurface,
  path: '[Core primitives]/Navigation',
)
Widget catchTopBarCapsuleContractStates(BuildContext context) => _titleMotion(
  'catch.top_bar.capsule_surface',
  rest: 'Back floats alone; the large title stands on the page.',
  scrolled: 'The small title has a capsule of its own.',
  topBar: _pieces,
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTopBarFadeSurface,
  path: '[Core primitives]/Navigation',
)
Widget catchTopBarFadeContractStates(BuildContext context) => _titleMotion(
  'catch.top_bar.fade_surface',
  rest: 'The page stands whole under the pieces.',
  scrolled: 'The page fades out behind them.',
  topBar: _pieces,
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchScreenTitleScope,
  path: '[Core patterns]/Viewport',
)
Widget catchScreenTitleScopeContractStates(BuildContext context) =>
    _titleMotion(
      'catch.screen.title_scope',
      rest: 'The bar and the card read where the title is.',
      scrolled: 'The title has moved into the bar.',
      titleCard: _statusCard(),
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSliverPageBody,
  path: '[Core patterns]/Viewport',
)
Widget catchSliverPageBodyContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchSliverPageBody',
      contractId: 'catch.screen.page_body',
      states: const ['short-content', 'overflowing-content'],
      children: [
        for (final (label, description, body) in const [
          (
            'short-content',
            'Held open under the title card, so an empty state centers.',
            Center(
              child: CatchText(
                'No guests yet',
                variant: CatchTextVariant.titleRow,
              ),
            ),
          ),
          ('overflowing-content', 'As tall as it needs.', _Guests()),
        ])
          WidgetbookContractStateCard(
            label: label,
            description: description,
            child: WidgetbookShellWindow(
              width: WidgetbookShellLayout.phone,
              height: WidgetbookShellLayout.screenHeight,
              sizeClass: CatchWindowSize.compact,
              child: CatchScreen(
                topBar: _carded,
                titleCard: _statusCard(),
                body: body,
              ),
            ),
          ),
      ],
    );
