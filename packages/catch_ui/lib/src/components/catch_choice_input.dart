import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_chip.dart';
import 'package:catch_ui/src/components/catch_chip_mode.dart';
import 'package:catch_ui/src/components/catch_choice_tile.dart';
import 'package:catch_ui/src/components/catch_field_choice_picked_notification.dart';
import 'package:material_ui/material_ui.dart';

/// Checked choices with caller-owned values and shared selection policy.
///
/// The default wraps compact chips; [CatchChoiceInput.described] stacks
/// full-width choices whose supporting copy belongs in the target. A null
/// [onChanged] disables every choice. In a form, several choices are a
/// `CatchMultiChoiceField`, and one of two to four short words is a
/// `CatchPageTabBar.segmented` in a `CatchControlField`.
class CatchChoiceInput<T> extends StatelessWidget {
  const CatchChoiceInput({
    super.key,
    required this.values,
    required this.itemLabelBuilder,
    required this.selected,
    required this.mode,
    required this.onChanged,
    this.allowEmptySelection = false,
    this.autoClose = false,
    this.itemAccentBuilder,
    this.itemFormatBuilder,
    this.itemKeyBuilder,
  }) : _itemSubtitleBuilder = null;

  const CatchChoiceInput.described({
    super.key,
    required this.values,
    required this.itemLabelBuilder,
    required String Function(T value) this._itemSubtitleBuilder,
    required this.selected,
    required this.onChanged,
    this.autoClose = false,
  }) : mode = CatchChipMode.single,
       allowEmptySelection = false,
       itemAccentBuilder = null,
       itemFormatBuilder = null,
       itemKeyBuilder = null;

  final List<T> values;
  final String Function(T value) itemLabelBuilder;
  final String Function(T value)? _itemSubtitleBuilder;
  final Set<T> selected;
  final CatchChipMode mode;
  final ValueChanged<Set<T>>? onChanged;
  final bool allowEmptySelection;

  /// Requests the nearest field's existing close protocol after a single
  /// choice callback completes. Multiple selection never requests closure.
  final bool autoClose;
  final Color? Function(T value)? itemAccentBuilder;

  /// The event format a chip stands for: its dot, and its fill once picked.
  final CatchFormat? Function(T value)? itemFormatBuilder;
  final Key? Function(T value)? itemKeyBuilder;

  @override
  Widget build(BuildContext context) {
    assert(
      _itemSubtitleBuilder == null || selected.length <= 1,
      'Described choices accept at most one selected value.',
    );
    final items = <Widget>[];
    for (final value in values) {
      final label = itemLabelBuilder(value);
      final key =
          itemKeyBuilder?.call(value) ??
          ValueKey(
            _itemSubtitleBuilder == null
                ? 'catch-field-choice-$label'
                : 'catch-field-option-card-$label',
          );
      final VoidCallback? action = onChanged == null
          ? null
          : () => _pickValue(context, value, selected);
      items.add(
        KeyedSubtree(
          key: _CatchChoiceValueKey<T>(value),
          child: _itemSubtitleBuilder == null
              ? CatchChip.choice(
                  key: key,
                  label: label,
                  selected: selected.contains(value),
                  mode: mode,
                  accent: itemAccentBuilder?.call(value),
                  dot: itemFormatBuilder?.call(value),
                  colourWhenSelected: itemFormatBuilder != null,
                  onPressed: action,
                )
              : CatchChoiceTile(
                  key: key,
                  title: label,
                  subtitle: _itemSubtitleBuilder(value),
                  selected: selected.contains(value),
                  onTap: action,
                ),
        ),
      );
    }
    if (_itemSubtitleBuilder != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const SizedBox(height: CatchSpacing.s2),
            items[index],
          ],
        ],
      );
    }
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: CatchFieldTokens.chipHorizontalGap,
        runSpacing: CatchFieldTokens.chipRunSpacing,
        children: items,
      ),
    );
  }

  void _pickValue(BuildContext context, T value, Set<T> supportedSelection) {
    final next = Set<T>.from(supportedSelection);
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
    if (mode == CatchChipMode.single && autoClose) {
      const CatchFieldChoicePickedNotification(
        autoClose: true,
      ).dispatch(context);
    }
  }
}

// Keep caller-provided chip keys separate from the group's value identity.
class _CatchChoiceValueKey<T> extends ValueKey<T> {
  const _CatchChoiceValueKey(super.value);
}
