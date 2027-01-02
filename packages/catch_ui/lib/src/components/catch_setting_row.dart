import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_settings_entry.dart';
import 'package:catch_ui/src/components/catch_toggle_input.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:flutter/widgets.dart';

/// One thing that is on or off, as a row and its switch. Tapping anywhere on
/// the row flips it.
///
/// A setting with more than two answers opens a picker: a [CatchLinkRow] with
/// the chosen answer as its value.
///
/// [CatchLinkRow]: CatchLinkRow
class CatchSettingRow extends StatelessWidget with CatchSettingsEntry {
  const CatchSettingRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.support,
    this.busy = false,
    this.semanticLabel,
  });

  final String title;

  /// Null while it is not known; the switch's place then stays empty.
  final bool? value;

  /// Null locks the switch, and it fades: the answer can't be changed now.
  final ValueChanged<bool>? onChanged;

  /// What the switch does. It wraps and is never cut.
  final String? support;

  /// Its change is being saved. It keeps its look and drops taps.
  final bool busy;

  /// The full words for a screen reader, where [title] leaves something out.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final onChanged = value == null || this.onChanged == null
        ? null
        : busy
        ? (bool _) {}
        : this.onChanged;
    return CatchIndexRow(
      title: title,
      // What is switched on is read whole: a form question runs to 240 letters.
      titleMaxLines: 12,
      meta: support,
      semanticLabel: semanticLabel,
      // The whole row is the switch, so it ticks as the switch does.
      onTap: onChanged == null
          ? null
          : () {
              catchSelectionHaptic();
              onChanged(!value!);
            },
      end: CatchRowEnd.control(
        CatchToggleInput(
          value: value,
          onChanged: onChanged,
          semanticLabel: semanticLabel ?? title,
        ),
      ),
    );
  }
}
