import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_settings_entry.dart';
import 'package:catch_ui/src/components/catch_toggle_input.dart';
import 'package:flutter/widgets.dart';

/// One thing that is on or off, as a row and its switch. Tapping anywhere on
/// the row flips it.
///
/// A setting with more than two answers opens a picker: a [CatchLinkRow] with
/// the chosen answer as its value.
///
/// [CatchLinkRow]: CatchLinkRow
class CatchSettingRow extends StatelessWidget implements CatchSettingsEntry {
  const CatchSettingRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.support,
    this.contract,
    this.contractExemption,
  });

  final String title;

  /// Null while it is not known; the switch's place then stays empty.
  final bool? value;

  /// Null locks the switch, such as while a change is being saved.
  final ValueChanged<bool>? onChanged;

  /// What the switch does. It wraps and is never cut.
  final String? support;

  /// The stored field this switch changes, for the form contract inventory.
  final CatchContractFieldConstraints? contract;

  /// @public why the switch changes no stored field; the form contract
  /// inventory reads it where the row is built.
  final String? contractExemption;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final onChanged = value == null ? null : this.onChanged;
    return CatchIndexRow(
      title: title,
      // What is switched on is read whole: a form question runs to 240 letters.
      titleMaxLines: 12,
      meta: support,
      onTap: onChanged == null ? null : () => onChanged(!value!),
      end: CatchRowEnd.control(
        CatchToggleInput(
          value: value,
          onChanged: onChanged,
          semanticLabel: title,
          contract: contract,
          contractExemption: contractExemption,
        ),
      ),
    );
  }
}
