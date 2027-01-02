import 'package:catch_ui/src/components/catch_field_label_text_mode.dart';
import 'package:catch_ui/src/components/catch_field_limits.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Gives the fields of one form their limits, so no field is told its own.
///
/// [limits] is keyed by what the form calls its fields, usually an enum; a
/// field names itself with `field:` and finds its limits here. With no required
/// limit among them, no field says it is optional; see [saysOptional].
/// [CatchFormScope.nothingRequired] is such a form without limits.
class CatchFormScope extends InheritedWidget {
  const CatchFormScope({super.key, required this.limits, required super.child});

  /// A form where nothing has to be filled in, such as a list's filters: no
  /// field in it says "Optional", and one that is can still be cleared.
  const CatchFormScope.nothingRequired({super.key, required super.child})
    : limits = const {};

  final Map<Object, CatchFieldLimits> limits;

  /// The limits of [field]: none when it does not name itself. A name no form
  /// above knows is a mistake, not a field without limits.
  static CatchFieldLimits limitsOf(BuildContext context, Object? field) {
    if (field == null) return const CatchFieldLimits();
    final limits = context
        .dependOnInheritedWidgetOfExactType<CatchFormScope>()
        ?.limits[field];
    assert(limits != null, 'No CatchFormScope above has limits for $field.');
    return limits ?? const CatchFieldLimits();
  }

  /// Whether a field that may be left empty says so. "Optional" marks the
  /// exception, so a form where nothing has to be filled in never says it. A
  /// field outside any form does.
  static bool saysOptional(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CatchFormScope>()
          ?.limits
          .values
          .any((limits) => limits.required) ??
      true;

  /// How a field's label reads, from the same facts as its rule: a field that
  /// must be answered can't call itself optional, and an optional one can't ask
  /// for an answer.
  static CatchFieldLabelTextMode labelModeOf(
    BuildContext context, {
    required Object? field,
    required bool optional,
    required bool empty,
    required String? error,
  }) {
    assert(
      !optional || !limitsOf(context, field).required,
      '$field is required by its form, so it cannot say it is optional.',
    );
    assert(
      !optional || !empty || error == null,
      'An optional field left empty is right, so it cannot say "$error".',
    );
    return optional && saysOptional(context)
        ? CatchFieldLabelTextMode.optional
        : CatchFieldLabelTextMode.visible;
  }

  @override
  bool updateShouldNotify(CatchFormScope oldWidget) =>
      !mapEquals(limits, oldWidget.limits);
}
