import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

String _clearSearchTooltip(String placeholder) => 'Clear $placeholder';

String _filterCountLabel(int count) => 'Filter, $count on';

/// One variant compact and wide, each at rest and once the body has scrolled.
class _Matrix extends StatelessWidget {
  const _Matrix(this.bar);

  final CatchTopBar bar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: CatchSpacing.s3,
    children: [
      for (final (width, sizeClass) in const [
        (WidgetbookShellLayout.phone, CatchWindowSize.compact),
        (WidgetbookShellLayout.wideBar, CatchWindowSize.medium),
      ])
        for (final scrolled in const [false, true])
          WidgetbookShellWindow(
            width: width,
            sizeClass: sizeClass,
            child: Builder(
              builder: (context) => ColoredBox(
                // A subject bar sits over its hero; the tile stands in for it.
                color: bar.variant == CatchTopBarVariant.subject
                    ? CatchTokens.of(context).tile
                    : CatchTokens.of(context).ground,
                child: CatchScreenScope(
                  data: CatchScreenScopeData(scrolled: scrolled),
                  child: bar,
                ),
              ),
            ),
          ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTopBar,
  path: '[Core primitives]/Navigation',
)
Widget catchSystemTopBarContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchTopBar',
    contractId: 'catch.top_bar',
    states: const [
      'tab-home',
      'tool',
      'subject',
      'step',
      'live',
      'moment',
      'tool-status',
      'tab-home-search',
    ],
    children: [
      for (final (label, description, bar) in [
        (
          'tab-home',
          'A tab\'s own screen: the tab name, nothing at its start, a bare '
              'toolbar glyph at its end.',
          CatchTopBar(
            variant: CatchTopBarVariant.tabHome,
            title: 'Events',
            actions: [
              CatchIconAction.toolbar(
                icon: CatchIcons.search,
                tooltip: 'Search',
                onPressed: () {},
              ),
            ],
          ),
        ),
        (
          'tool',
          'A pushed screen: a bare back glyph, the event it belongs to over '
              'the title, and a text action.',
          CatchTopBar(
            variant: CatchTopBarVariant.tool,
            kicker: 'Sunday long run',
            title: 'Edit event',
            back: CatchTopBarBack(onPressed: () {}),
            action: CatchTopBarAction(label: 'Save', onPressed: () {}),
          ),
        ),
        (
          'subject',
          'Over a hero: transparent, back on a translucent circle, titles '
              'hidden until the body scrolls.',
          CatchTopBar(
            variant: CatchTopBarVariant.subject,
            title: 'Harbor Social',
            back: CatchTopBarBack(onPressed: () {}),
          ),
        ),
        (
          'step',
          'A step in a flow: its position over the title and a segmented '
              'meter.',
          CatchTopBar(
            variant: CatchTopBarVariant.step,
            title: 'When is it?',
            back: CatchTopBarBack(onPressed: () {}),
            step: const CatchTopBarStep(
              index: 2,
              total: 5,
              label: 'Step 2 of 5',
            ),
          ),
        ),
        (
          'live',
          'The live console: the status under the title, the live badge.',
          CatchTopBar(
            variant: CatchTopBarVariant.live,
            title: 'Thursday social run',
            status: '42 checked in',
            live: 'Live · 9:04 PM',
            back: CatchTopBarBack(onPressed: () {}),
          ),
        ),
        (
          'moment',
          'A full-screen moment: close alone, at the start.',
          CatchTopBar(
            variant: CatchTopBarVariant.moment,
            back: CatchTopBarBack(close: true, onPressed: () {}),
          ),
        ),
      ])
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: _Matrix(bar),
        ),
      WidgetbookContractStateCard(
        label: 'tool-status',
        description:
            'A pushed bar with all three lines: context, title and status.',
        child: _Matrix(
          CatchTopBar(
            variant: CatchTopBarVariant.tool,
            kicker: 'Sunday long run',
            title: 'Check-in',
            status: 'Started 7:02 · 38 checked in',
            back: CatchTopBarBack(onPressed: () {}),
            actions: [
              CatchActionMenu<String>(
                tooltip: 'More',
                onSelected: widgetbookIgnoreString,
                items: [
                  CatchActionMenuItem(
                    value: 'share',
                    label: 'Share',
                    icon: CatchIcons.share,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'tab-home-search',
        description: 'On a desktop a search field starts the actions.',
        child: WidgetbookShellWindow(
          width: WidgetbookShellLayout.wideDesktop,
          sizeClass: CatchWindowSize.expanded,
          child: CatchTopBar(
            variant: CatchTopBarVariant.tabHome,
            title: 'People',
            search: const CatchTopBarSearch(
              copy: CatchSearchFieldCopy(
                searchLabel: 'Search',
                clearTooltip: _clearSearchTooltip,
                closeSearchLabel: 'Close search',
                filterLabel: 'Filter',
                filterCountLabel: _filterCountLabel,
              ),
              placeholder: 'Find a guest or an event',
              tooltip: 'Search',
            ),
          ),
        ),
      ),
    ],
  );
}
