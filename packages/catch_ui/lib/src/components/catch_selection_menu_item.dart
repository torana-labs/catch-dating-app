import 'package:material_ui/material_ui.dart';

@immutable
class CatchSelectionMenuItem<T> {
  const CatchSelectionMenuItem({
    required this.value,
    required this.label,
    this.sublabel,
    this.icon,
    this.enabled = true,
    this.searchTerms = const [],
  });

  final T value;
  final String label;
  final String? sublabel;
  final IconData? icon;
  final bool enabled;

  /// Other words a `CatchSearchSheet` finds it by, such as a country's code.
  final List<String> searchTerms;
}
