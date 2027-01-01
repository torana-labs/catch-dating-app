import 'package:catch_ui/src/components/catch_chip_mode.dart';
import 'package:catch_ui/src/components/catch_choice_input.dart';
import 'package:catch_ui/src/components/catch_control_field.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_multi_choice_sheet.dart';
import 'package:catch_ui/src/components/catch_picker_field.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/components/catch_sheet.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Several choices at once: a few stay in view as chips, and a longer list
/// opens in a sheet from a box that names the chosen ones.
///
/// Every tap counts at once; the form saves. Unless it is [optional] the last
/// choice stays, and past [max] no more are taken: a tap that changes nothing
/// says why. One of several is a `CatchChoiceField`.
class CatchMultiChoiceField<T extends Object> extends StatefulWidget
    with CatchOutlinedField {
  const CatchMultiChoiceField({
    super.key,
    required this.label,
    required this.values,
    required this.options,
    required this.onChanged,
    this.help,
    this.error,
    this.optional = false,
    this.max,
    this.placeholder,
  }) : assert(max == null || max > 1, 'One of several is a CatchChoiceField.');

  /// The longest list that stays in view.
  static const inViewUpTo = 8;

  final String label;
  final Set<T> values;
  final List<CatchSelectionMenuItem<T>> options;

  /// Null locks the field.
  final ValueChanged<Set<T>>? onChanged;
  final String? help;
  final String? error;
  final bool optional;

  /// The most that may be chosen; null takes them all.
  final int? max;

  /// What the box of a longer list says while nothing is chosen, such as
  /// "Any hotel"; null says "Choose one or more".
  final String? placeholder;

  @override
  State<CatchMultiChoiceField<T>> createState() =>
      _CatchMultiChoiceFieldState<T>();
}

class _CatchMultiChoiceFieldState<T extends Object>
    extends State<CatchMultiChoiceField<T>> {
  bool _open = false;

  /// Why the last tap changed nothing.
  String? _refused;

  void _change(Set<T> values) {
    final refused = CatchMultiChoiceSheet.refusal(
      context,
      widget.values,
      values,
      needsOne: !widget.optional,
      max: widget.max,
    );
    if (_refused != refused) setState(() => _refused = refused);
    if (refused == null) widget.onChanged?.call(values);
  }

  Future<void> _openSheet() async {
    setState(() => _open = true);
    await showCatchBottomSheet<void>(
      context: context,
      builder: (_) => CatchMultiChoiceSheet<T>(
        title: widget.label,
        options: widget.options,
        values: widget.values,
        needsOne: !widget.optional,
        max: widget.max,
        onChanged: _change,
      ),
    );
    if (mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final CatchMultiChoiceField(:options, :values, :onChanged) = widget;
    final copy = CatchCopyScope.of(context);
    if (options.length <= CatchMultiChoiceField.inViewUpTo) {
      final byValue = {for (final option in options) option.value: option};
      return CatchControlField(
        label: widget.label,
        help: _refused ?? widget.help,
        error: widget.error,
        optional: widget.optional,
        child: CatchChoiceInput<T>(
          values: [...byValue.keys],
          itemLabelBuilder: (value) => byValue[value]!.label,
          itemFormatBuilder: (value) => byValue[value]!.format,
          selected: values.intersection(byValue.keys.toSet()),
          mode: CatchChipMode.multiple,
          allowEmptySelection: true,
          onChanged: onChanged == null ? null : _change,
        ),
      );
    }
    final chosen = [
      for (final option in options)
        if (values.contains(option.value)) option.label,
    ];
    return CatchPickerField(
      label: widget.label,
      text: chosen.isEmpty ? null : chosen.join(', '),
      placeholder: widget.placeholder ?? copy.chooseSeveral,
      help: widget.help,
      error: widget.error,
      optional: widget.optional,
      open: _open,
      onOpen: onChanged == null ? null : _openSheet,
      onClear: widget.optional && onChanged != null
          ? () => onChanged({})
          : null,
    );
  }
}
