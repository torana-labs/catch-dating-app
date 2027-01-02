import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_menu.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/components/catch_picker_field.dart';
import 'package:catch_ui/src/components/catch_search_sheet.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/components/catch_selection_sheet.dart';
import 'package:catch_ui/src/components/catch_sheet.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_section_part.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:material_ui/material_ui.dart';

/// One choice from a list: the box shows the chosen one and opens the rest.
///
/// On a phone the list is a sheet, and on a wide window a menu under the box. A
/// list longer than [searchFrom] opens with a search instead, with [pinned]
/// over the rest, unless it is [ordered]. Wording wraps, in the box and in the list. An [optional]
/// choice can be taken out again.
///
/// Two or three short choices read better in view, as chips or a segmented
/// control.
class CatchChoiceField<T extends Object> extends StatefulWidget
    with CatchOutlinedField {
  const CatchChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.help,
    this.error,
    this.optional = false,
    this.placeholder,
    this.pinned = const [],
    this.ordered = false,
    this.opensOn,
  }) : assert(
         opensOn == null || ordered,
         'Only an ordered list opens somewhere.',
       );

  /// The longest list that is read rather than searched.
  static const searchFrom = 15;

  final String label;
  final T? value;
  final List<CatchSelectionMenuItem<T>> options;

  /// Null locks the field. It hears null only when an [optional] choice is
  /// taken out.
  final ValueChanged<T?>? onChanged;
  final String? help;
  final String? error;
  final bool optional;

  /// What the empty box says; null says "Choose one".
  final String? placeholder;

  /// The few most people want from a list that is searched.
  final List<T> pinned;

  /// The options run from small to large, such as lengths of time. People find
  /// theirs by scrolling, so a long list opens at the chosen one, not with a
  /// search.
  final bool ordered;

  /// Where an [ordered] list opens while nothing is chosen.
  final T? opensOn;

  @override
  State<CatchChoiceField<T>> createState() => _CatchChoiceFieldState<T>();
}

class _CatchChoiceFieldState<T extends Object>
    extends State<CatchChoiceField<T>> {
  final _menu = MenuController();
  bool _open = false;

  bool get _long => widget.options.length > CatchChoiceField.searchFrom;
  bool get _searches => _long && !widget.ordered;

  void _pick(T? picked) {
    if (picked != null && picked != widget.value) {
      widget.onChanged?.call(picked);
    }
  }

  Future<void> _openSheet() async {
    setState(() => _open = true);
    final picked = _searches
        ? await showCatchSearchSheet<T>(
            context: context,
            title: widget.label,
            items: widget.options,
            value: widget.value,
            pinned: widget.pinned,
          )
        : await showCatchBottomSheet<T>(
            context: context,
            builder: (_) => CatchSelectionSheet<T?>(
              title: widget.label,
              items: widget.options,
              value: widget.value,
              opensOn: widget.opensOn,
            ),
          );
    if (!mounted) return;
    setState(() => _open = false);
    _pick(picked);
  }

  @override
  Widget build(BuildContext context) {
    final onChanged = widget.onChanged;
    final chosen = widget.options
        .where((option) => option.value == widget.value)
        .firstOrNull;
    // A phone and a long list open a sheet; the menu under the box stays shut.
    final sheet =
        _long || CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    return CatchMenu<T>.anchored(
      controller: _menu,
      items: [
        if (!sheet)
          for (final option in widget.options)
            CatchMenuItem<T>(
              value: option.value,
              label: option.label,
              sublabel: option.sublabel,
              icon: option.icon,
              format: option.format,
              selected: option.value == widget.value,
              variant: CatchMenuItemVariant.choice,
            ),
      ],
      onSelected: (picked, _) {
        if (picked != widget.value) catchSelectionHaptic();
        _pick(picked);
      },
      builder: (context, menu, _) => CatchPickerField(
        label: widget.label,
        text: chosen?.label,
        format: chosen?.format,
        placeholder: widget.placeholder,
        help: widget.help,
        error: widget.error,
        optional: widget.optional,
        open: sheet ? _open : menu.isOpen,
        onOpen: onChanged == null || widget.options.isEmpty
            ? null
            : sheet
            ? _openSheet
            : () => menu.isOpen ? menu.close() : menu.open(),
        onClear: widget.optional && onChanged != null
            ? () => onChanged(null)
            : null,
      ),
    );
  }
}
