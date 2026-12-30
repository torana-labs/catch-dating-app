import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_empty_reason_rows.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/patterns/catch_skeleton.dart';
import 'package:flutter/widgets.dart';

/// Design-system `Section`: the one way to group information, laid out by
/// [CatchListSection].
///
/// There is one shape: a section title, then rows that start on the page's
/// edge. The page body or the sheet sets the side margin, so a section takes no
/// padding of its own; compose sections in `CatchSectionList` with no ad-hoc
/// gaps. Settings that a switch turns on follow the switch in the same section.
///
/// While its rows are on their way it is [CatchSection.loading], and when they
/// could not be read it is [CatchSection.failed]. Both keep the heading, so
/// the page does not jump and a part that failed is never simply missing.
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
  }) : assert(empty == null || whenEmpty == null, 'whenEmpty replaces empty.'),
       _loadingRows = null,
       _failure = null;

  /// The section before its rows arrive: its heading over [rows] rows in
  /// outline.
  const CatchSection.loading({
    super.key,
    this.title,
    this.kicker,
    this.note,
    this.container = CatchSectionVariant.plain,
    int rows = 2,
  }) : assert(rows > 0),
       _loadingRows = rows,
       _failure = null,
       action = null,
       dividers = CatchSectionPlacement.between,
       empty = null,
       whenEmpty = null,
       timeline = false,
       columns = null,
       footer = null,
       children = const [];

  /// The section when its rows could not be read: its heading over one row
  /// that says so, with the retry at its end.
  ///
  /// [message] names what could not load: "We couldn’t load your helpers".
  const CatchSection.failed({
    super.key,
    this.title,
    this.kicker,
    this.container = CatchSectionVariant.plain,
    required String message,
    required String retryLabel,
    required VoidCallback? onRetry,
  }) : _loadingRows = null,
       _failure = (message: message, retryLabel: retryLabel, onRetry: onRetry),
       note = null,
       action = null,
       dividers = CatchSectionPlacement.between,
       empty = null,
       whenEmpty = null,
       timeline = false,
       columns = null,
       footer = null,
       children = const [];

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
  final int? _loadingRows;
  final ({String message, String retryLabel, VoidCallback? onRetry})? _failure;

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
    children: switch ((_loadingRows, _failure, whenEmpty)) {
      (final rows?, _, _) => [
        for (var row = 0; row < rows; row++)
          CatchSkeleton.content(
            child: CatchIndexRow(
              title: row.isEven
                  ? CatchSkeleton.sampleRecordTitle
                  : CatchSkeleton.samplePersonName,
              subtitle: CatchSkeleton.sampleDescriptionText,
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
          ),
      ],
      (_, final failure?, _) => [
        CatchIndexRow(
          title: failure.message,
          titleMaxLines: 3,
          onTap: null,
          end: switch (failure.onRetry) {
            null => const CatchRowEnd.none(),
            final onRetry => CatchRowEnd.action(
              label: failure.retryLabel,
              onPressed: onRetry,
            ),
          },
        ),
      ],
      (_, _, final reason?) when children.isEmpty => catchEmptyReasonRows(
        reason,
      ),
      _ => children,
    },
  );
}
