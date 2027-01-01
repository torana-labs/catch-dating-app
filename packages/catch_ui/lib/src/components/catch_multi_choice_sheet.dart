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
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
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
    this.max,
  });

  final String title;
  final List<CatchSelectionMenuItem<T>> options;
  final Set<T> values;
  final ValueChanged<Set<T>> onChanged;

  /// Whether the last choice stays ticked. The sheet says why once it is tapped.
  final bool needsOne;

  /// The most that can be ticked, said the same way; null takes them all.
  final int? max;

  /// Why [next] can't take the place of [values], or null where it can.
  static String? refusal(
    BuildContext context,
    Set<Object> values,
    Set<Object> next, {
    required bool needsOne,
    required int? max,
  }) {
    final copy = CatchCopyScope.of(context);
    if (next.isEmpty && needsOne) return copy.keepOne;
    // One can always be taken out, even while too many are chosen.
    final full = max != null && next.length > max;
    return full && next.length > values.length ? copy.pickUpTo(max) : null;
  }

  @override
  State<CatchMultiChoiceSheet<T>> createState() =>
      _CatchMultiChoiceSheetState<T>();
}

class _CatchMultiChoiceSheetState<T extends Object>
    extends State<CatchMultiChoiceSheet<T>> {
  late Set<T> _values = widget.values;
  String _query = '';
  String? _refused;

  void _tick(T value, bool chosen) {
    final values = chosen ? {..._values, value} : _values.difference({value});
    final refused = CatchMultiChoiceSheet.refusal(
      context,
      _values,
      values,
      needsOne: widget.needsOne,
      max: widget.max,
    );
    if (_refused != refused) setState(() => _refused = refused);
    if (refused != null) return;
    catchSelectionHaptic();
    setState(() => _values = values);
    widget.onChanged(values);
  }

  @override
  Widget build(BuildContext context) {
    final typed = foldedSearch(_query.trim());
    final why = switch (_refused) {
      final refused? => CatchText(
        refused,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      null => null,
    };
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
      return CatchSheet.sections(
        [
          CatchStack(gap: CatchStackGap.g8, children: [?why, list]),
        ],
        title: widget.title,
        secondary: done,
      );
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
              child: CatchStack(gap: CatchStackGap.g8, children: [?why, list]),
            ),
          ),
        ],
      ),
    );
  }
}
