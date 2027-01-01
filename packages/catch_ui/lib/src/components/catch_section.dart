import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_section_action.dart';
import 'package:catch_ui/src/components/catch_section_more.dart';
import 'package:catch_ui/src/components/catch_section_more_row.dart';
import 'package:flutter/widgets.dart';

/// Design-system `Section`: the one way to group information, laid out by
/// [CatchListSection].
///
/// There is one shape: a section title, then rows that start on the page's
/// edge. The page body or the sheet sets the side margin, so a section takes no
/// padding of its own; compose sections in `CatchSectionList` with no ad-hoc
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
  final CatchSectionMore? more;

  /// Support text or a control under the rows.
  final Widget? footer;
  final List<Widget> children;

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
      ...children,
      if (more case final more?) CatchSectionMoreRow(more),
    ],
  );
}
