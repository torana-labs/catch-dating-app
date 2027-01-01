import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_settings_entry.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:flutter/widgets.dart';

/// A label and its value, to read and not to tap: "Phone number", "Paid on".
///
/// A short value ends the label's line. One that would take more than half the
/// row, and does not fit beside the label, goes under it and wraps, so a
/// receipt number or an address is never cut.
///
/// One [action] may use the value where it stands: Copy, Export, Open file. The
/// value then goes under the label, beside the button. An [icon] is for a fact
/// among link rows that have one, so their titles line up; its value goes under
/// the label as theirs does.
class CatchFactRow extends StatelessWidget implements CatchSettingsEntry {
  const CatchFactRow({
    super.key,
    required this.label,
    required this.value,
    this.action,
    this.icon,
  });

  final String label;

  /// Null while it is not known; the row then shows its label alone.
  final String? value;
  final CatchRowEndAction? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final value = this.value?.trim() ?? '';
      final width =
          constraints.maxWidth -
          (CatchBoxScope.of(context) ? 0 : CatchSectionSurface.inset * 2);
      final valueWidth = catchIndexRowTitleWidth(
        context,
        value,
        CatchTextStyles.rowValue(context),
      );
      final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
      final beside =
          action == null &&
          icon == null &&
          !value.contains('\n') &&
          (valueWidth <= width * (largeText ? 0.25 : 0.5) ||
              catchIndexRowTitleWidth(context, label, null) +
                      CatchSpacing.s3 +
                      valueWidth <=
                  width);
      return CatchIndexRow(
        title: label,
        icon: icon,
        // A form question runs to 240 letters, and it is read whole.
        titleMaxLines: 12,
        meta: beside || value.isEmpty ? null : value,
        onTap: null,
        end:
            action ??
            (beside ? CatchRowEnd.value(value) : const CatchRowEnd.none()),
      );
    },
  );
}
