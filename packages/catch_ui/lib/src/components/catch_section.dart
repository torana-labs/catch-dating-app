import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_empty_reason_layout.dart';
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
    this.whenEmpty,
    this.timeline = false,
    this.columns,
    this.container = CatchSectionVariant.plain,
    this.footer,
    required this.children,
  }) : assert(empty == null || whenEmpty == null, 'whenEmpty replaces empty.');

  final String? title;
  final String? kicker;
  final String? note;
  final CatchSectionAction? action;
  final CatchSectionPlacement dividers;
  final String? empty;

  /// Why there are no [children], when there are none. A section of rows from
  /// data says this, or builds its rows from a `CatchFilled` list.
  final CatchEmptyReason? whenEmpty;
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
    // While the section is empty its row carries the action, so a heading that
    // offers to make the same thing does not say it twice. A link to another
    // screen stays.
    action:
        children.isEmpty &&
            !(action?.opens ?? true) &&
            (whenEmpty?.offersAction ?? false)
        ? null
        : action,
    dividers: dividers,
    empty: empty,
    timeline: timeline,
    columns: columns,
    container: container,
    footer: footer,
    children: switch (whenEmpty) {
      final reason? when children.isEmpty => CatchEmptyReasonLayout.rowsFor(
        reason,
      ),
      _ => children,
    },
  );
}
