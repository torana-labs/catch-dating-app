import 'package:catch_ui/src/components/catch_field_limits.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Gives the fields of one form their limits, so no field is told its own.
///
/// [limits] is keyed by what the form calls its fields, usually an enum; a
/// field names itself with `field:` and finds its limits here.
class CatchFormScope extends InheritedWidget {
  const CatchFormScope({super.key, required this.limits, required super.child});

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

  @override
  bool updateShouldNotify(CatchFormScope oldWidget) =>
      !mapEquals(limits, oldWidget.limits);
}
