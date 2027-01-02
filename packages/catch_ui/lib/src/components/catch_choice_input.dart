import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_chip.dart';
import 'package:catch_ui/src/components/catch_chip_mode.dart';
import 'package:material_ui/material_ui.dart';

/// Checked choices with caller-owned values and shared selection policy.
///
/// Compact chips that wrap. A null [onChanged] disables every choice. In a
/// form, several choices are a `CatchMultiChoiceField`, one of two to four
/// short words is a `CatchPageTabBar.segmented` in a `CatchControlField`, and
/// answers that need a sentence each are `CatchChoiceRow`s in a section.
class CatchChoiceInput<T> extends StatelessWidget {
  const CatchChoiceInput({
    super.key,
    required this.values,
    required this.itemLabelBuilder,
    required this.selected,
    required this.mode,
    required this.onChanged,
    this.allowEmptySelection = false,
    this.itemFormatBuilder,
    this.itemKeyBuilder,
  });

  final List<T> values;
  final String Function(T value) itemLabelBuilder;
  final Set<T> selected;
  final CatchChipMode mode;
  final ValueChanged<Set<T>>? onChanged;
  final bool allowEmptySelection;

  /// The event format a chip stands for: its dot, and its fill once picked.
  final CatchFormat? Function(T value)? itemFormatBuilder;
  final Key? Function(T value)? itemKeyBuilder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: CatchFieldTokens.chipHorizontalGap,
        runSpacing: CatchFieldTokens.chipRunSpacing,
        children: [
          for (final value in values)
            KeyedSubtree(
              key: _CatchChoiceValueKey<T>(value),
              child: CatchChip.choice(
                key:
                    itemKeyBuilder?.call(value) ??
                    ValueKey('catch-field-choice-${itemLabelBuilder(value)}'),
                label: itemLabelBuilder(value),
                selected: selected.contains(value),
                mode: mode,
                dot: itemFormatBuilder?.call(value),
                colourWhenSelected: itemFormatBuilder != null,
                onPressed: onChanged == null ? null : () => _pickValue(value),
              ),
            ),
        ],
      ),
    );
  }

  void _pickValue(T value) {
    final next = Set<T>.from(selected);
    if (mode == CatchChipMode.multiple) {
      if (next.contains(value)) {
        if (!allowEmptySelection && next.length == 1) return;
        next.remove(value);
      } else {
        next.add(value);
      }
    } else {
      final wasSelected = next.contains(value);
      next.clear();
      if (!wasSelected || !allowEmptySelection) next.add(value);
    }
    onChanged!(next);
  }
}

// Keep caller-provided chip keys separate from the group's value identity.
class _CatchChoiceValueKey<T> extends ValueKey<T> {
  const _CatchChoiceValueKey(super.value);
}
