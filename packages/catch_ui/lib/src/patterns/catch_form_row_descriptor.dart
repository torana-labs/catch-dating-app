import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Type-preserving dispatch for the four form row descriptions.
///
/// Callers choose the result type; row descriptions contain no render methods.
typedef CatchFormRowVisitor<P, R> = ({
  R Function(CatchFormReadRow<P> row) read,
  R Function(CatchFormTextRow<P> row) text,
  R Function<T>(CatchFormSingleChoiceRow<P, T> row) singleChoice,
  R Function<T>(CatchFormMultiChoiceRow<P, T> row) multiChoice,
});

/// P is the patch type committed by the owning surface.
sealed class CatchFormRowDescriptor<P> {
  const CatchFormRowDescriptor({
    required this.id,
    required this.icon,
    required this.label,
  });

  final String id;
  final IconData icon;
  final String label;

  String get accordionKey => id;

  /// Dispatches without erasing a choice row's item type or producing UI.
  R accept<R>(CatchFormRowVisitor<P, R> visitor);
}

final class CatchFormReadRow<P> extends CatchFormRowDescriptor<P> {
  const CatchFormReadRow({
    required super.id,
    required super.icon,
    required super.label,
    required this.body,
  });

  final String body;

  @override
  R accept<R>(CatchFormRowVisitor<P, R> visitor) => visitor.read(this);
}

final class CatchFormTextRow<P> extends CatchFormRowDescriptor<P> {
  const CatchFormTextRow({
    required super.id,
    required super.icon,
    required super.label,
    required this.currentValue,
    required this.validationCopy,
    required this.patchForValue,
    this.fieldName,
    this.currentFieldValue,
    this.emptyValueText,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.sentences,
    this.autofillHints,
    this.validator,
    this.toFieldValue,
    this.contract,
    this.inputFormatters,
    this.normalizeInput,
  });

  final String currentValue;
  final CatchFormValidationCopy validationCopy;
  final Object? currentFieldValue;
  final String? fieldName;
  final String? emptyValueText;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;
  final Object? Function(String value)? toFieldValue;
  final CatchContractFieldConstraints? contract;
  final List<TextInputFormatter>? inputFormatters;
  final String Function(String value)? normalizeInput;
  final P Function(Object? value) patchForValue;

  int? get effectiveMaxLength =>
      CatchContractFieldPolicy.effectiveMaxLength(contract, null);

  List<TextInputFormatter>? get effectiveInputFormatters =>
      CatchContractFieldPolicy.effectiveInputFormatters(
        contract,
        inputFormatters,
      );

  String? validate(String value) => CatchContractFieldPolicy.validateText(
    copy: validationCopy,
    label: label,
    value: value,
    contract: contract,
    explicitValidator: validator,
  );

  @override
  R accept<R>(CatchFormRowVisitor<P, R> visitor) => visitor.text(this);
}

/// One of a few, or none. The row opens the list, and a pick saves at once.
final class CatchFormSingleChoiceRow<P, T> extends CatchFormRowDescriptor<P> {
  const CatchFormSingleChoiceRow({
    required super.id,
    required super.icon,
    required super.label,
    required this.values,
    required this.itemLabel,
    required this.value,
    required this.patchForValue,
    this.fieldName,
    this.emptyValueText,
    this.opensOn,
    this.contractValue,
    this.contract,
  });

  final List<T> values;
  final String Function(T value) itemLabel;
  final T? value;
  final String? fieldName;

  /// What the row says while nothing is chosen, such as "Do you smoke?".
  final String? emptyValueText;

  /// Where a long list opens while nothing is chosen.
  final T? opensOn;
  final String Function(T value)? contractValue;
  final CatchContractFieldConstraints? contract;
  final P Function(T? value) patchForValue;

  @override
  String get accordionKey => fieldName ?? id;

  @override
  R accept<R>(CatchFormRowVisitor<P, R> visitor) =>
      visitor.singleChoice<T>(this);
}

/// Several of a few, drafted in the row and saved with Done.
final class CatchFormMultiChoiceRow<P, T> extends CatchFormRowDescriptor<P> {
  const CatchFormMultiChoiceRow({
    required super.id,
    required super.icon,
    required super.label,
    required this.values,
    required this.itemLabel,
    required this.selected,
    required this.patchForValues,
    this.fieldName,
    this.contractValue,
    this.contract,
  });

  final List<T> values;
  final String Function(T value) itemLabel;
  final List<T> selected;
  final String? fieldName;
  final String Function(T value)? contractValue;
  final CatchContractFieldConstraints? contract;
  final P Function(List<T> values) patchForValues;

  @override
  String get accordionKey => fieldName ?? id;

  @override
  R accept<R>(CatchFormRowVisitor<P, R> visitor) =>
      visitor.multiChoice<T>(this);
}
