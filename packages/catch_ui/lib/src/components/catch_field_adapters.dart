part of 'catch_field.dart';

// Native-control adaptation behind the Field facade.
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
