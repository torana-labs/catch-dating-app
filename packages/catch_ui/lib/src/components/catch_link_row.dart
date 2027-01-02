import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_settings_entry.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// A row that opens something: a page, a sheet, a picker.
///
/// It ends in a chevron on Apple platforms, after the [value] when there is
/// one. Text that opens nothing is a [CatchFactRow], and a switch is a
/// [CatchSettingRow].
///
/// [CatchFactRow]: CatchFactRow
/// [CatchSettingRow]: CatchSettingRow
class CatchLinkRow extends StatelessWidget with CatchSettingsEntry {
  const CatchLinkRow({
    super.key,
    required this.title,
    required this.onTap,
    this.support,
    this.icon,
    this.value,
    this.badge,
    this.iconTone = CatchIndexRowTone.neutral,
    this.emphasis = CatchIndexRowEmphasis.regular,
    this.busy = false,
    this.selected = false,
    this.destructive = false,
    this.semanticLabel,
  });

  final String title;

  /// Null while it can't open, such as during a save. The row keeps its
  /// chevron, so nothing moves.
  final VoidCallback? onTap;

  /// What is behind the row. It wraps and is never cut.
  final String? support;

  /// Give every row of a list an icon or none, so their titles line up.
  final IconData? icon;

  /// What is chosen now, or one short count or status.
  final String? value;

  /// One status after the title that is not the normal case, such as
  /// "6 min over".
  final CatchIndexRowBadge? badge;

  /// The icon's color, where it says what kind of thing the row is about.
  final CatchIndexRowTone iconTone;

  /// Unread while nobody has opened it: the title is bold, with a dot at the
  /// end.
  final CatchIndexRowEmphasis emphasis;

  /// It is opening: a spinner takes the chevron's place, and a tap does
  /// nothing.
  final bool busy;

  /// What it opens stands beside the list now.
  final bool selected;

  /// What opens deletes something, so the title is in the danger ink.
  final bool destructive;

  /// The full words for a screen reader, where [title] leaves something out,
  /// such as whom a "Disconnect" is about.
  final String? semanticLabel;

  @override
  bool get deletes => destructive;

  @override
  Widget build(BuildContext context) {
    // CatchIndexRow drops the chevron after a value once the tap is gone, and
    // the value would jump to the edge. So it keeps a tap that nothing reaches.
    final held = onTap == null && value != null && !busy;
    final row = CatchIndexRow(
      title: title,
      titleMaxLines: 12,
      titleStyle: destructive
          ? CatchTextVariant.titleRow
                .style(
                  CatchRootScope.sizeClassOf(context),
                  register: CatchRootScope.registerOf(context),
                  inList: true,
                )
                .copyWith(color: CatchTokens.of(context).danger)
          : null,
      meta: support,
      selected: selected,
      semanticLabel: semanticLabel,
      badge: badge,
      icon: icon,
      iconTone: destructive ? CatchIndexRowTone.danger : iconTone,
      emphasis: emphasis,
      onTap: held
          ? () {}
          : busy
          ? null
          : onTap,
      end: busy || value == null
          ? CatchRowEnd.opens(busy: busy)
          : CatchRowEnd.value(value),
    );
    if (!held) return row;
    return Semantics(
      button: true,
      enabled: false,
      label:
          semanticLabel ?? [title, ?badge?.label, ?support, ?value].join(', '),
      excludeSemantics: true,
      child: ExcludeFocus(child: AbsorbPointer(child: row)),
    );
  }
}
