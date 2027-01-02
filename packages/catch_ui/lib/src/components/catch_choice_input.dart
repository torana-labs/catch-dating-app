import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_chip.dart';
import 'package:material_ui/material_ui.dart';

/// Several of [values] at once, as chips that wrap. A null [onChanged] locks
/// them. In a form it stands in a `CatchMultiChoiceField`.
class CatchChoiceInput<T> extends StatelessWidget {
  const CatchChoiceInput({
    super.key,
    required this.values,
    required this.itemLabelBuilder,
    required this.selected,
    required this.onChanged,
    this.itemFormatBuilder,
  });

  final List<T> values;
  final String Function(T value) itemLabelBuilder;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onChanged;

  /// The event format a chip stands for: its dot, and its fill once picked.
  final CatchFormat? Function(T value)? itemFormatBuilder;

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
              child: CatchChip.selectable(
                key: ValueKey('catch-field-choice-${itemLabelBuilder(value)}'),
                label: itemLabelBuilder(value),
                selected: selected.contains(value),
                dot: itemFormatBuilder?.call(value),
                onChanged: onChanged == null
                    ? null
                    : (on) => onChanged!(
                        on
                            ? {...selected, value}
                            : ({...selected}..remove(value)),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

// Keep caller-provided chip keys separate from the group's value identity.
class _CatchChoiceValueKey<T> extends ValueKey<T> {
  const _CatchChoiceValueKey(super.value);
}
