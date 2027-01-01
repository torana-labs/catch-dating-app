import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/components/catch_menu_row.dart';
import 'package:catch_ui/src/components/catch_section.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/components/catch_sheet.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:material_ui/material_ui.dart';

/// Phone-friendly selection surface with mutually-exclusive row semantics.
///
/// The choices share one box, and a long list opens with the chosen one in
/// view. [actions] do something other than choose, such
/// as starting a new one, so they sit in a box of their own under it and
/// never show as chosen.
class CatchSelectionSheet<T> extends StatefulWidget {
  const CatchSelectionSheet({
    super.key,
    required this.title,
    required this.items,
    required this.value,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<CatchSelectionMenuItem<T>> items;
  final List<CatchSelectionMenuItem<T>> actions;
  final T value;

  @override
  State<CatchSelectionSheet<T>> createState() => _CatchSelectionSheetState<T>();
}

class _CatchSelectionSheetState<T> extends State<CatchSelectionSheet<T>> {
  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    // A list taller than the sheet opens where the chosen one is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chosen.currentContext case final row?) {
        Scrollable.ensureVisible(row, alignment: 0.5);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final CatchSelectionSheet(:title, :subtitle, :items, :actions, :value) =
        widget;
    return CatchSheet.sections(
      [
        for (final (key, variant, rows) in [
          ('list', CatchMenuItemVariant.choice, items),
          ('actions', CatchMenuItemVariant.action, actions),
        ])
          if (rows.isNotEmpty)
            CatchSection(
              key: ValueKey('catch-selection-sheet-$key'),
              children: [
                for (final item in rows)
                  KeyedSubtree(
                    key:
                        variant == CatchMenuItemVariant.choice &&
                            item.value == value
                        ? _chosen
                        : null,
                    child: CatchMenuRow<T>.sheet(
                      key: ValueKey<Object?>(item.value),
                      item: CatchMenuItem<T>(
                        value: item.value,
                        label: item.label,
                        sublabel: item.sublabel,
                        icon: item.icon,
                        selected:
                            variant == CatchMenuItemVariant.choice &&
                            item.value == value,
                        enabled: item.enabled,
                        variant: variant,
                      ),
                      onSelected: (selected, _) {
                        if (variant == CatchMenuItemVariant.choice &&
                            selected != value) {
                          catchSelectionHaptic();
                        }
                        Navigator.of(context).pop(selected);
                      },
                    ),
                  ),
              ],
            ),
      ],
      title: title,
      subtitle: subtitle,
    );
  }
}

Future<T?> showCatchSelectionSheet<T>({
  required BuildContext context,
  required String title,
  required List<CatchSelectionMenuItem<T>> items,
  required T value,
  String? subtitle,
}) => showCatchBottomSheet<T>(
  context: context,
  builder: (_) => CatchSelectionSheet<T>(
    title: title,
    subtitle: subtitle,
    items: items,
    value: value,
  ),
);
