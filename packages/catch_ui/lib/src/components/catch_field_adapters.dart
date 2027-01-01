part of 'catch_field.dart';

// Contract normalization and native-control adaptation behind the Field facade.
CatchField<T> _catchFieldOptionCards<T>({
  required CatchFieldCopy? copy,
  Key? key,
  required String title,
  CatchContractFieldConstraints? contract,
  String Function(T value)? contractValueBuilder,
  required List<T> values,
  required String Function(T value) itemTitleBuilder,
  required String Function(T value) itemDescriptionBuilder,
  required T selected,
  required ValueChanged<T>? onChanged,
  CatchFieldMode disclosureMode = CatchFieldMode.localCollapsed,
  ValueChanged<bool>? onOpenChanged,
  VoidCallback? onCancel,
  VoidCallback? onSubmit,
  Set<WidgetState> states = const <WidgetState>{},
  String? helperText,
  IconData? icon,
}) {
  final supportedValues = CatchContractFieldPolicy.supportedChoiceValues(
    contract,
    values,
    contractValueBuilder,
    multi: false,
  );
  assert(
    supportedValues.isNotEmpty,
    'CatchField.optionCards needs at least one value.',
  );
  assert(
    supportedValues.contains(selected),
    'CatchField.optionCards selected must be allowed by the schema '
    'contract.',
  );
  return CatchField<T>.control(
    copy: copy,
    key: key,
    title: title,
    contract: contract,
    body: itemTitleBuilder(selected),
    disclosureMode: disclosureMode,
    onOpenChanged: onOpenChanged,
    onCancel: onCancel,
    onSubmit: onSubmit,
    states: states,
    helperText: helperText,
    icon: icon,
    child: CatchChoiceInput<T>.described(
      values: supportedValues,
      selected: {selected},
      autoClose: onSubmit == null,
      onChanged: !states.contains(WidgetState.disabled) && onChanged != null
          ? (selection) => onChanged(selection.single)
          : null,
      itemLabelBuilder: itemTitleBuilder,
      itemSubtitleBuilder: itemDescriptionBuilder,
    ),
  );
}

CatchField<T> _catchFieldSelect<T>({
  required CatchFieldCopy? copy,
  Key? key,
  required String title,
  CatchContractFieldConstraints? contract,
  String? contractExemption,
  String Function(T value)? contractValueBuilder,
  required List<T> values,
  required String Function(T item) itemLabelBuilder,
  T? value,
  String? hintText,
  Widget? leading,
  ValueChanged<T?>? onChanged,
  FormFieldValidator<T>? onValidate,
  Set<WidgetState> states = const <WidgetState>{},
  bool showLabel = true,
  String? helperText,
}) {
  final supportedValues = CatchContractFieldPolicy.supportedChoiceValues(
    contract,
    values,
    contractValueBuilder,
    multi: false,
  );
  assert(
    supportedValues.toSet().length == supportedValues.length,
    'CatchField.select values must be unique.',
  );
  return CatchField<T>._select(
    copy: copy,
    key: key,
    title: title,
    contract: contract,
    contractExemption: contractExemption,
    values: List<Object?>.unmodifiable(supportedValues),
    itemLabelBuilder: (item) => itemLabelBuilder(item as T),
    value: value,
    onSelectChanged: onChanged == null ? null : (item) => onChanged(item as T?),
    selectValidator: onValidate == null
        ? null
        : (item) => onValidate(item as T?),
    placeholder: hintText,
    leading: leading,
    showLabel: showLabel,
    helperText: helperText,
    states: states,
  );
}

String _resolveFieldEmptyValueText(
  CatchFieldCopy copy, {
  required String title,
  String? emptyValueText,
}) {
  final label = title.trim();
  final explicit = emptyValueText?.trim();
  if (explicit != null &&
      explicit.isNotEmpty &&
      explicit.toLowerCase() != label.toLowerCase()) {
    return explicit;
  }
  return CatchField.defaultEmptyValueText(copy, label);
}
