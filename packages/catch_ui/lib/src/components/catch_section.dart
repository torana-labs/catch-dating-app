import 'package:catch_ui/src/components/catch_list_section.dart';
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
    this.container = CatchSectionVariant.plain,
    this.footer,
    required this.children,
  });

  /// Bridge for `event_defaults_details_body.dart`, which another change
  /// holds. It draws the ordinary section; remove it when that file moves.
  const CatchSection.fieldRows({
    Key? key,
    String? title,
    bool first = false,
    required List<Widget> children,
  }) : this(key: key, title: title, children: children);

  final String? title;
  final String? kicker;
  final String? note;
  final CatchSectionAction? action;
  final CatchSectionPlacement dividers;
  final String? empty;
  final bool timeline;
  final int? columns;
  final CatchSectionVariant container;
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
    container: container,
    footer: footer,
    children: children,
  );
}
