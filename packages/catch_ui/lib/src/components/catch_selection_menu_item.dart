import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class CatchSelectionMenuItem<T> {
  const CatchSelectionMenuItem({
    required this.value,
    required this.label,
    this.sublabel,
    this.icon,
    this.format,
    this.enabled = true,
    this.searchTerms = const [],
  });

  final T value;
  final String label;
  final String? sublabel;
  final IconData? icon;

  /// Puts a dot in this format's colour before the label. It only decorates:
  /// the label says it all.
  final CatchFormat? format;
  final bool enabled;

  /// Other words a `CatchSearchSheet` finds it by, such as a country's code.
  final List<String> searchTerms;
}
