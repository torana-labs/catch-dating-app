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
    this.opensOn,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<CatchSelectionMenuItem<T>> items;
  final List<CatchSelectionMenuItem<T>> actions;
  final T value;

  /// The one in view when the list opens with nothing chosen.
  final T? opensOn;

  @override
  State<CatchSelectionSheet<T>> createState() => _CatchSelectionSheetState<T>();
}

class _CatchSelectionSheetState<T> extends State<CatchSelectionSheet<T>> {
  bool _shown = false;

  /// A list taller than the sheet opens where the chosen one is. The sheet
  /// builds its rows after it has measured itself, so the row asks for this.
  void _show(BuildContext row) {
    if (_shown) return;
    _shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (row.mounted) Scrollable.ensureVisible(row, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final CatchSelectionSheet(
      :title,
      :subtitle,
      :items,
      :actions,
      :value,
      :opensOn,
    ) = widget;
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
                  Builder(
                    builder: (row) {
                      final chosen =
                          variant == CatchMenuItemVariant.choice &&
                          item.value == value;
                      if (chosen ||
                          variant == CatchMenuItemVariant.choice &&
                              item.value == opensOn &&
                              !items.any((item) => item.value == value)) {
                        _show(row);
                      }
                      return CatchMenuRow<T>.sheet(
                        key: ValueKey<Object?>(item.value),
                        item: CatchMenuItem<T>(
                          value: item.value,
                          label: item.label,
                          sublabel: item.sublabel,
                          icon: item.icon,
                          format: item.format,
                          selected: chosen,
                          enabled: item.enabled,
                          variant: variant,
                        ),
                        besideDots: rows.any((item) => item.format != null),
                        onSelected: (selected, _) {
                          if (variant == CatchMenuItemVariant.choice &&
                              selected != value) {
                            catchSelectionHaptic();
                          }
                          Navigator.of(context).pop(selected);
                        },
                      );
                    },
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
