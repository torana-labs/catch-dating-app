import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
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
/// value then goes under the label, beside the button.
class CatchFactRow extends StatelessWidget with CatchSettingsEntry {
  const CatchFactRow({
    super.key,
    required this.label,
    required this.value,
    this.support,
    this.icon,
    this.rank,
    this.badge,
    this.meter,
    this.selected = false,
    this.action,
  });

  final String label;

  /// Null while it is not known; the row then shows its label alone.
  final String? value;

  /// What the label means, under it, such as why there are no refunds. It wraps
  /// and is never cut. A [value] too long for the label's line comes first.
  final String? support;

  /// Only where each row of a list has one and each says something else.
  final IconData? icon;

  /// Its place in the list, such as 1 for who won.
  final int? rank;

  /// Where it stands, after the label: "Paid", "Overdue".
  final CatchIndexRowBadge? badge;

  /// How far along it is, as wide as the text.
  final CatchIndexRowProgress? meter;

  /// The one that is about the reader, such as their own team.
  final bool selected;
  final CatchRowEndAction? action;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final value = this.value?.trim() ?? '';
      final width =
          constraints.maxWidth -
          (CatchBoxScope.of(context) ? 0 : CatchSectionSurface.inset * 2) -
          (icon == null
              ? 0
              : GeneratedCatchSizeTokens.avatarMd + CatchSpacing.s4);
      final valueWidth = catchIndexRowTitleWidth(
        context,
        value,
        CatchTextStyles.rowValue(context),
      );
      final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
      final beside =
          action == null &&
          !value.contains('\n') &&
          (valueWidth <= width * (largeText ? 0.25 : 0.5) ||
              support == null &&
                  catchIndexRowTitleWidth(context, label, null) +
                          CatchSpacing.s3 +
                          valueWidth <=
                      width);
      return CatchIndexRow(
        title: label,
        // A form question runs to 240 letters, and it is read whole.
        titleMaxLines: 12,
        icon: icon,
        rank: rank,
        badge: badge,
        progress: meter,
        selected: selected,
        body: beside || support == null ? null : value,
        meta: support ?? (beside ? null : value),
        onTap: null,
        end:
            action ??
            (beside ? CatchRowEnd.value(value) : const CatchRowEnd.none()),
      );
    },
  );
}
