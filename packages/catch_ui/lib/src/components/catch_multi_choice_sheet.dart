import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_action_row.dart';
import 'package:catch_ui/src/components/catch_checkbox_input.dart';
import 'package:catch_ui/src/components/catch_choice_field.dart';
import 'package:catch_ui/src/components/catch_dock_action.dart';
import 'package:catch_ui/src/components/catch_search_field.dart';
import 'package:catch_ui/src/components/catch_search_match.dart';
import 'package:catch_ui/src/components/catch_section.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/components/catch_sheet.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:material_ui/material_ui.dart';

/// Picks several from a list, one tick at a time, until Done or a swipe closes
/// it. Each tick counts at once.
///
/// A list longer than `CatchChoiceField.searchFrom` has a search over it.
/// Picking one is a `CatchSelectionSheet` or a `CatchSearchSheet`.
class CatchMultiChoiceSheet<T extends Object> extends StatefulWidget {
  const CatchMultiChoiceSheet({
    super.key,
    required this.title,
    required this.options,
    required this.values,
    required this.onChanged,
    this.needsOne = false,
  });

  final String title;
  final List<CatchSelectionMenuItem<T>> options;
  final Set<T> values;
  final ValueChanged<Set<T>> onChanged;

  /// Whether the last choice stays ticked.
  final bool needsOne;

  @override
  State<CatchMultiChoiceSheet<T>> createState() =>
      _CatchMultiChoiceSheetState<T>();
}

class _CatchMultiChoiceSheetState<T extends Object>
    extends State<CatchMultiChoiceSheet<T>> {
  late Set<T> _values = widget.values;
  String _query = '';

  void _tick(T value, bool chosen) {
    final values = chosen ? {..._values, value} : _values.difference({value});
    if (values.isEmpty && widget.needsOne) return;
    catchSelectionHaptic();
    setState(() => _values = values);
    widget.onChanged(values);
  }

  @override
  Widget build(BuildContext context) {
    final typed = foldedSearch(_query.trim());
    final list = CatchSection(
      empty: CatchCopyScope.of(context).noMatches,
      children: [
        for (final option in widget.options)
          if (typed.isEmpty || matchesSearch(option, typed))
            CatchCheckboxInput(
              key: ValueKey<Object?>(option.value),
              value: _values.contains(option.value),
              label: option.label,
              description: option.sublabel,
              onChanged: option.enabled
                  ? (chosen) => _tick(option.value, chosen)
                  : null,
            ),
      ],
    );
    final done = CatchDockAction(
      label: CatchCopyScope.of(context).field.doneLabel,
      onPressed: () => Navigator.of(context).pop(),
    );
    if (widget.options.length <= CatchChoiceField.searchFrom) {
      return CatchSheet.sections([list], title: widget.title, secondary: done);
    }
    return CatchSheet.page(
      title: widget.title,
      footer: CatchActionRow(secondary: done),
      child: Column(
        children: [
          Padding(
            padding: CatchInsets.pageHorizontal.copyWith(
              bottom: CatchSpacing.s3,
            ),
            child: CatchSearchField(
              value: _query,
              onChanged: (query) => setState(() => _query = query),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: CatchInsets.pageHorizontal,
              child: list,
            ),
          ),
        ],
      ),
    );
  }
}
