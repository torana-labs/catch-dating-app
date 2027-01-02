import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_action_menu_item.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_menu.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:material_ui/material_ui.dart';

/// The "…" control and the commands under it.
///
/// There is one on a header, last in the bar, whoever may use its commands: it
/// parts them into sections ([CatchActionMenuItem.startsSection]) of at most
/// [CatchLayout.actionMenuMaxItems], such as what changes only for a host and
/// then what changes the room for everyone. A longer list is a page of its own.
class CatchActionMenu<T> extends StatefulWidget implements CatchRowControl {
  const CatchActionMenu({
    super.key,
    required this.items,
    required this.tooltip,
    this.onSelected,
    this.enabled = true,
    this.busy = false,
    this.variant = CatchIconActionVariant.bordered,
  }) : assert(tooltip != '', 'CatchActionMenu requires an accessible tooltip.');

  final List<CatchActionMenuItem<T>> items;
  final ValueChanged<T>? onSelected;
  final String tooltip;
  final bool enabled;

  /// A command picked here is on its way: a spinner takes the dots' place, and
  /// the menu opens again once it is done.
  final bool busy;
  final CatchIconActionVariant variant;

  /// In a debug build, reports a [header] that drew more than one
  /// [CatchActionMenu], however deep inside its own widgets or views they are:
  /// two "…" side by side say nothing about which holds what. Always true, for
  /// an assert.
  @internal
  static bool debugOneIn(BuildContext header) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!header.mounted) return;
      final tooltips = <String>[];
      void visit(Element element) {
        if (element.widget case final CatchActionMenu<Object?> menu) {
          tooltips.add(menu.tooltip);
        }
        element.visitChildren(visit);
      }

      header.visitChildElements(visit);
      if (tooltips.length < 2) return;
      throw FlutterError.fromParts([
        ErrorSummary('A header has ${tooltips.length} "…" menus.'),
        ErrorDescription('They are: ${tooltips.join(', ')}.'),
        ErrorHint(
          'Put every command in one CatchActionMenu and part them with '
          'CatchActionMenuItem.startsSection.',
        ),
      ]);
    });
    return true;
  }

  @override
  State<CatchActionMenu<T>> createState() => _CatchActionMenuState<T>();
}

class _CatchActionMenuState<T> extends State<CatchActionMenu<T>> {
  final _controller = MenuController();

  bool get _canOpen =>
      widget.enabled && !widget.busy && widget.items.isNotEmpty;

  /// How many commands the longest section has.
  static int _longestSection(List<CatchActionMenuItem<Object?>> items) {
    var longest = 0;
    var section = 0;
    for (final item in items) {
      section = item.startsSection ? 1 : section + 1;
      longest = math.max(longest, section);
    }
    return longest;
  }

  @override
  Widget build(BuildContext context) {
    assert(
      _longestSection(widget.items) <= CatchLayout.actionMenuMaxItems,
      'A section of a CatchActionMenu holds at most five commands. Part them '
      'with startsSection, or use a selection control or a page.',
    );
    assert(
      widget.items.every(
        (item) => item.enabled || (item.sublabel?.trim().isNotEmpty ?? false),
      ),
      'Disabled action-menu rows need a reason. Informational status does not '
      'belong in an action menu.',
    );
    final menuWidth = CatchLayout.menuWidthFor(
      // Larger words take a wider menu, as far as the window lets them.
      preferredWidth: MediaQuery.textScalerOf(
        context,
      ).scale(CatchLayout.actionMenuWidth),
      viewportWidth: MediaQuery.sizeOf(context).width,
    );

    return CatchMenu<T>.anchored(
      controller: _controller,
      width: menuWidth,
      alignmentOffset: Offset(
        CatchLayout.actionMenuAlignmentXFor(menuWidth),
        CatchLayout.menuAnchorGap,
      ),
      items: [
        for (final item in widget.items)
          CatchMenuItem<T>(
            value: item.value,
            label: item.label,
            sublabel: item.sublabel,
            icon: item.icon,
            danger: item.isDestructive,
            enabled: item.enabled,
            startsSection: item.startsSection,
          ),
      ],
      onSelected: (value, _) => widget.onSelected?.call(value),
      builder: (context, controller, child) {
        return CatchIconAction(
          tooltip: widget.tooltip,
          variant: widget.variant,
          status: widget.enabled
              ? CatchIconActionStatus.enabled
              : CatchIconActionStatus.disabled,
          onPressed: _canOpen
              ? () => controller.isOpen ? controller.close() : controller.open()
              : null,
          child: widget.busy
              ? const CatchLoadingIndicator()
              : Icon(CatchIcons.more, size: CatchIconSize.md),
        );
      },
    );
  }
}
