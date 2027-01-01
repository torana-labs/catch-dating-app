import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_section_action.dart';
import 'package:catch_ui/src/components/catch_section_more.dart';
import 'package:catch_ui/src/components/catch_section_more_row.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// Design-system `Section`: the one way to group information, laid out by
/// [CatchListSection].
///
/// There is one shape: a section title, then rows that start on the page's
/// edge. The page body or the sheet sets the side margin, so a section takes no
/// padding of its own; compose sections in `CatchPageBody.sections` with no ad-hoc
/// gaps. Settings that a switch turns on follow the switch in the same section.
class CatchSection extends StatelessWidget {
  const CatchSection({
    super.key,
    this.title,
    this.kicker,
    this.note,
    this.action,
    this.dividers = CatchSectionPlacement.between,
    this.empty,
    this.timeline = false,
    this.columns,
    // Every section draws the same box. It goes with the last screen naming it.
    CatchSectionVariant container = CatchSectionVariant.plain,
    this.more,
    this.footer,
    required this.children,
  });

  final String? title;
  final String? kicker;
  final String? note;
  final CatchSectionAction? action;
  final CatchSectionPlacement dividers;
  final String? empty;
  final bool timeline;
  final int? columns;

  /// The rest of the list, as its last row; null when the list is all here.
  /// Under no rows at all it follows [empty] ("Nobody matches so far."). While
  /// it loads or after it failed it stands alone: then nobody knows that there
  /// is nothing.
  final CatchSectionMore? more;

  /// Support text or a control under the rows.
  final Widget? footer;
  final List<Widget> children;

  /// Nothing here so far, with more to look through.
  bool get _emptySoFar {
    final more = this.more;
    return children.isEmpty &&
        more != null &&
        more.error == null &&
        more.status == CatchButtonStatus.idle;
  }

  @override
  Widget build(BuildContext context) => CatchListSection(
    title: title,
    kicker: kicker,
    note: note,
    action: action,
    dividers: dividers,
    empty: empty,
    timeline: timeline,
    columns: columns,
    footer: footer,
    children: [
      if (empty case final empty? when _emptySoFar)
        CatchText(
          empty,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ...children,
      if (more case final more?) CatchSectionMoreRow(more),
    ],
  );
}
