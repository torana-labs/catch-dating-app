import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/components/catch_menu_row.dart';
import 'package:catch_ui/src/components/catch_section.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/components/catch_sheet.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:material_ui/material_ui.dart';

/// Phone-friendly selection surface with mutually-exclusive row semantics.
///
/// The choices share one box. [actions] do something other than choose, such
/// as starting a new one, so they sit in a box of their own under it and
/// never show as chosen.
class CatchSelectionSheet<T> extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return CatchSheet.standard(
      title: title,
      subtitle: subtitle,
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          for (final (key, variant, rows) in [
            ('list', CatchMenuItemVariant.choice, items),
            ('actions', CatchMenuItemVariant.action, actions),
          ])
            if (rows.isNotEmpty)
              CatchSection(
                key: ValueKey('catch-selection-sheet-$key'),
                children: [
                  for (final item in rows)
                    CatchMenuRow<T>.sheet(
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
                ],
              ),
        ],
      ),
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
