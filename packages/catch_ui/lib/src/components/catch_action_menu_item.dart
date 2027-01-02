import 'package:material_ui/material_ui.dart';

class CatchActionMenuItem<T> {
  const CatchActionMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.sublabel,
    this.enabled = true,
    this.isDestructive = false,
    this.startsSection = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? sublabel;
  final bool enabled;
  final bool isDestructive;

  /// Whether a line goes before this command, parting it from the ones above.
  final bool startsSection;
}
