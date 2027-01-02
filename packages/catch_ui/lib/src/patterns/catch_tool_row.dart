import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_count_badge.dart';
import 'package:catch_ui/src/components/catch_menu.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:flutter/widgets.dart';

/// The row of tools above a list: its order, its filters, which view it shows,
/// picking several. They stand 8 apart and go on to the next line where they
/// don't fit.
///
/// A list with a search field opens its filters from the button inside that
/// field, so it has no tool for them.
class CatchToolRow extends StatelessWidget {
  const CatchToolRow({super.key, required this.children});

  /// [CatchToolButton]s and [CatchToolMenu]s, then the chips that filter with one
  /// tap.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CatchStack(
    direction: CatchStackDirection.row,
    gap: CatchStackGap.g8,
    align: CatchStackAlign.center,
    wrap: true,
    children: children,
  );
}

/// One tool of a [CatchToolRow]: 36 tall, in the fill of a row's button. What a
/// page is for is its primary button, never a tool.
class CatchToolButton extends StatelessWidget {
  const CatchToolButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.count = 0,
    this.semanticsLabel,
    this.status = CatchButtonStatus.idle,
  });

  final String label;

  /// Null while the tool has nothing to work on.
  final VoidCallback? onPressed;
  final IconData? icon;

  /// How many are on, such as filters; zero shows no number.
  final int count;

  /// What a screen reader says for [label] and [count].
  final String? semanticsLabel;
  final CatchButtonStatus status;

  @override
  Widget build(BuildContext context) => CatchButton.tool(
    label: label,
    onPressed: onPressed,
    leading: icon == null ? null : CatchIcon(icon!),
    trailing: count > 0 ? CatchCountBadge.label(count: count) : null,
    semanticsLabel: semanticsLabel,
    status: status,
  );
}

/// A button that names the choice in force and opens the others.
///
/// In a [CatchToolRow] it picks the view a list shows, for a page whose tabs
/// already stand above it. Over a map, [CatchToolMenu.floating] sets what the
/// map measures, such as the distance around a person.
class CatchToolMenu<T> extends StatelessWidget {
  const CatchToolMenu({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.semanticsLabel,
  }) : icon = null,
       _floating = false;

  /// The same over a map or a photo: the pill that stands with the round
  /// [CatchIconActionVariant.float] buttons, with an [icon] that says what the
  /// choice is about.
  const CatchToolMenu.floating({
    super.key,
    required IconData this.icon,
    required this.options,
    required this.selected,
    required this.onChanged,
    required String this.semanticsLabel,
  }) : _floating = true;

  final bool _floating;
  final IconData? icon;

  /// What there is to choose from; the menu says how many each holds.
  final List<CatchOption<T>> options;

  /// The choice in force, which the button names and the menu marks.
  final T selected;
  final ValueChanged<T> onChanged;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => CatchMenu<T>.anchored(
    items: [
      for (final option in options)
        CatchMenuItem(
          value: option.value,
          label: [option.label, ?option.count].join(' '),
          variant: CatchMenuItemVariant.choice,
          selected: option.value == selected,
        ),
    ],
    onSelected: (value, _) => onChanged(value),
    builder: (context, menu, _) {
      final label = options
          .firstWhere((option) => option.value == selected)
          .label;
      final expand = CatchIcon(CatchIcons.expand, size: CatchIconSize.xs);
      void toggle() => menu.isOpen ? menu.close() : menu.open();
      return _floating
          ? CatchButton.floating(
              icon: icon,
              label: label,
              trailing: expand,
              semanticsLabel: semanticsLabel,
              onPressed: toggle,
            )
          : CatchButton.tool(
              label: label,
              semanticsLabel: semanticsLabel,
              trailing: expand,
              onPressed: toggle,
            );
    },
  );
}
