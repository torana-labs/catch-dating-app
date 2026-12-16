import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

/// Rows standing in for one view: enough body to scroll.
class _Rows extends StatelessWidget {
  const _Rows(this.names);

  final List<String> names;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s5),
    child: CatchStack(
      gap: CatchStackGap.g12,
      children: [
        for (final name in names)
          CatchSurface(
            child: CatchText(name, variant: CatchTextVariant.titleRow),
          ),
      ],
    ),
  );
}

/// The People tab as a view screen: People, Messages and Forms, each with
/// its own header action, switching in place.
class _PeopleViews extends StatefulWidget {
  const _PeopleViews({this.initial = 'people', this.dock = false});

  final String initial;
  final bool dock;

  @override
  State<_PeopleViews> createState() => _PeopleViewsState();
}

class _PeopleViewsState extends State<_PeopleViews> {
  late String _selected = widget.initial;

  @override
  Widget build(BuildContext context) => CatchViewScreen<String>(
    topBar: const CatchTopBar(
      variant: CatchTopBarVariant.tabHome,
      kicker: 'Harbor Social',
      title: 'People',
    ),
    label: 'People views',
    selected: _selected,
    onSelected: (view) => setState(() => _selected = view),
    views: [
      CatchScreenView(
        value: 'people',
        label: 'People',
        actions: [
          CatchButton(
            label: 'Add',
            leading: CatchIcon(CatchIcons.add, size: CatchIconSize.md),
            onPressed: () {},
          ),
        ],
        body: const _Rows([
          'Aarav Mehta',
          'Diya Kapoor',
          'Kabir Singh',
          'Meera Iyer',
          'Rohan Das',
          'Sana Khan',
        ]),
      ),
      CatchScreenView(
        value: 'messages',
        label: 'Messages',
        actions: [
          CatchButton(
            label: 'Message',
            leading: CatchIcon(CatchIcons.add, size: CatchIconSize.md),
            onPressed: () {},
          ),
        ],
        dock: widget.dock
            ? CatchDock(
                primary: CatchDockAction(
                  label: 'Message everyone',
                  onPressed: () {},
                ),
              )
            : null,
        body: const _Rows(['Tara Nair', 'Rohan Das', 'Meera Iyer']),
      ),
      const CatchScreenView(
        value: 'forms',
        label: 'Forms',
        body: _Rows(['Join the Sunday run', 'Supper club waitlist']),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchViewScreen,
  path: '[Core patterns]/Viewport',
)
Widget catchViewScreenContractStates(BuildContext context) {
  final states = <(String, String, Widget)>[
    (
      'first-view',
      'One header and a pinned switcher over the first view.',
      const _PeopleViews(),
    ),
    (
      'other-view',
      'Another view under the same header: a switch never pushes a page.',
      const _PeopleViews(initial: 'forms'),
    ),
    (
      'view-actions',
      'The header carries the shown view actions.',
      const _PeopleViews(initial: 'messages'),
    ),
    (
      'view-dock',
      'A view may bring its own dock.',
      const _PeopleViews(initial: 'messages', dock: true),
    ),
    (
      'in-shell',
      'Inside a phone shell, above the bottom bar.',
      CatchAppShell(
        navigation: widgetbookShellNavigation(active: 'people'),
        child: const _PeopleViews(),
      ),
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchViewScreen',
    contractId: 'catch.screen.views',
    states: const [
      'first-view',
      'other-view',
      'view-actions',
      'view-dock',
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
