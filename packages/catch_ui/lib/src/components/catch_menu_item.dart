import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

enum CatchMenuItemVariant { action, choice }

class CatchMenuItem<T> {
  const CatchMenuItem({
    required this.value,
    required this.label,
    this.sublabel,
    this.icon,
    this.format,
    this.selected = false,
    this.danger = false,
    this.enabled = true,
    this.variant = CatchMenuItemVariant.action,
    this.startsSection = false,
    this.onSelected,
  }) : assert(
         !selected || variant == CatchMenuItemVariant.choice,
         'Only choice rows can be selected.',
       );

  final T value;
  final String label;
  final String? sublabel;
  final IconData? icon;

  /// Puts a dot in this format's colour before the label. It only decorates:
  /// the label says it all.
  final CatchFormat? format;
  final bool selected;
  final bool danger;
  final bool enabled;
  final CatchMenuItemVariant variant;
  final bool startsSection;
  final ValueChanged<T>? onSelected;
}
