import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/patterns/catch_form_list.dart';
import 'package:material_ui/material_ui.dart';

/// One choice in a form row: a tap opens the list, and a pick saves at once.
///
/// "Clear" comes with the list once something is chosen. A save that fails
/// brings the saved choice back, with the reason under it.
class CatchFormSingleChoiceField<P, T> extends StatefulWidget {
  const CatchFormSingleChoiceField({
    super.key,
    required this.descriptor,
    required this.scope,
    required this.errorTextBuilder,
  });

  final CatchFormSingleChoiceRow<P, T> descriptor;
  final CatchFormRowScope<P> scope;
  final CatchFormErrorText errorTextBuilder;

  @override
  State<CatchFormSingleChoiceField<P, T>> createState() =>
      _CatchFormSingleChoiceFieldState<P, T>();
}

/// What the sheet hands back: "Clear" is a null [value], and a sheet that was
/// closed hands back nothing.
typedef _Pick<T> = ({T? value});

class _CatchFormSingleChoiceFieldState<P, T>
    extends State<CatchFormSingleChoiceField<P, T>> {
  final _saveState = CatchFormSaveState();
  late T? _saved = widget.descriptor.value;
  late T? _value = _saved;

  @override
  void initState() {
    super.initState();
    _saveState.addListener(_saveChanged);
  }

  void _saveChanged() => setState(() {});

  @override
  void didUpdateWidget(CatchFormSingleChoiceField<P, T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.descriptor.id != widget.descriptor.id ||
        oldWidget.descriptor.value != widget.descriptor.value) {
      _value = _saved = widget.descriptor.value;
    }
  }

  @override
  void dispose() {
    _saveState.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final CatchFormSingleChoiceField(:descriptor, :scope) = widget;
    // Another row that is open closes, as when it is opened itself.
    scope.collapse();
    final items = [
      for (final value in CatchContractFieldPolicy.supportedChoiceValues(
        descriptor.contract,
        descriptor.values,
        descriptor.contractValue,
        multi: false,
      ))
        CatchSelectionMenuItem<_Pick<T>>(
          value: (value: value),
          label: descriptor.itemLabel(value),
        ),
    ];
    final actions = [
      if (_value != null)
        CatchSelectionMenuItem<_Pick<T>>(
          value: (value: null),
          label:
              scope.fieldCopy.clearLabel ??
              scope.fieldCopy.clearTooltip(descriptor.label),
        ),
    ];
    final picked = await showCatchBottomSheet<_Pick<T>>(
      context: context,
      builder: (_) => items.length > CatchChoiceField.searchFrom
          ? CatchSearchSheet<_Pick<T>>(
              title: descriptor.label,
              items: items,
              actions: actions,
              value: (value: _value),
            )
          : CatchSelectionSheet<_Pick<T>>(
              title: descriptor.label,
              items: items,
              actions: actions,
              value: (value: _value),
            ),
    );
    if (!mounted || picked == null || picked.value == _value) return;
    _value = picked.value;
    final saved = await _saveState.submit(
      () => scope.save(descriptor.patchForValue(picked.value)),
    );
    if (!mounted) return;
    setState(() => saved ? _saved = picked.value : _value = _saved);
  }

  @override
  Widget build(BuildContext context) {
    final CatchFormSingleChoiceField(:descriptor, :scope) = widget;
    final value = _value;
    final error = _saveState.error;
    final empty = scope.fieldCopy.emptyValueText(descriptor.label);
    if (value == null &&
        error == null &&
        _saveState.status == CatchFieldStatus.idle) {
      return CatchField.add(
        copy: scope.fieldCopy,
        icon: descriptor.icon,
        title: empty,
        onTap: _open,
      );
    }
    return CatchField.nav(
      copy: scope.fieldCopy,
      icon: descriptor.icon,
      title: descriptor.label,
      body: value == null ? null : descriptor.itemLabel(value),
      bodyMaxLines: 4,
      placeholder: empty,
      status: _saveState.status,
      error: error == null ? null : widget.errorTextBuilder(context, error),
      onTap: _open,
    );
  }
}
