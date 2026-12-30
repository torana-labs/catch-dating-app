import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:catch_ui/src/components/catch_section.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_page_body.dart';
import 'package:catch_ui/src/patterns/catch_screen_collapse.dart';
import 'package:catch_ui/src/patterns/catch_skeleton.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The number a page is about, such as a month's net, with the line that says
/// what it is.
@immutable
class CatchTitleCardFigure {
  const CatchTitleCardFigure({
    this.key,
    required this.value,
    required this.label,
    this.loading = false,
  });

  final Key? key;
  final String value;
  final String label;

  /// Holds the figure's place while it is read.
  final bool loading;
}

/// The first card of a pushed page: its title, and the one thing worth knowing
/// or doing before anything else on it.
///
/// `CatchScreen.titleCard` places it, at the top of the page's scroll. It
/// repeats nothing: the title and the context line are the screen's
/// `CatchTopBar`'s, which on a phone leaves them to the card and shows its own
/// small title, with [summary] under it, once the card's title has scrolled
/// under it. On wider windows the bar keeps its title and the card shows the
/// rest.
///
/// Use it where the page has something to report: a status ([badge]), a number
/// ([figure]) or a main action ([actions]). A page that only holds a list or a
/// form takes no card; its bar's title starts large instead.
///
/// The parts read in one order: context line, title with its [badge], [line],
/// [selector], [figure], [actions], then [rows], which are rows of a section
/// and draw as one.
class CatchTitleCard extends StatelessWidget {
  const CatchTitleCard({
    super.key,
    this.badge,
    this.line,
    this.selector,
    this.figure,
    this.actions = const <CatchButton>[],
    this.rows = const <Widget>[],
    this.summary,
  });

  /// Where the page's subject stands: "Live", "Waiting".
  final CatchBadge? badge;

  /// One or two sentences on what the page is for, or what happens next.
  final String? line;

  /// The one control that changes what the card shows, such as a month.
  final Widget? selector;
  final CatchTitleCardFigure? figure;

  /// Up to two buttons, the main one first.
  final List<CatchButton> actions;

  /// Facts that belong to the title, as rows.
  final List<Widget> rows;

  /// The fact the small bar keeps once the card has scrolled away, such as
  /// "₹41,400 in December". Null keeps only the title.
  final String? summary;

  @override
  Widget build(BuildContext context) {
    assert(actions.length <= 2, 'A title card has up to two actions.');
    final scope = CatchScreenCollapseScope.maybeOf(context);
    // Where the bar shows the title itself the card leaves it out.
    final inCard = scope?.overBody ?? false;
    final title = inCard ? scope?.title : null;
    final kicker = inCard ? scope?.kicker : null;
    final figure = this.figure;
    final badge = this.badge;
    final head = [
      if (kicker != null)
        CatchText(
          kicker,
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.secondary,
        ),
      if (title != null)
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          align: CatchStackAlign.center,
          wrap: true,
          children: [
            CatchScreenHeading(
              child: Semantics(
                header: true,
                child: CatchText(title, variant: CatchTextVariant.pageTitle),
              ),
            ),
            ?badge,
          ],
        )
      else
        ?badge,
      if (line case final line?) CatchText(line, tone: CatchTextTone.secondary),
    ];
    final figureText = figure == null
        ? null
        : CatchStack(
            gap: CatchStackGap.none,
            children: [
              CatchText(
                figure.value,
                key: figure.key,
                variant: CatchTextVariant.displayLg,
                numeric: true,
              ),
              CatchText(
                figure.label,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          );
    final parts = [
      if (head.isNotEmpty) CatchStack(gap: CatchStackGap.g4, children: head),
      ?selector,
      if (figureText != null)
        figure!.loading ? CatchSkeleton.content(child: figureText) : figureText,
      if (actions.isNotEmpty)
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: actions,
        ),
    ];
    if (parts.isEmpty && rows.isEmpty) return const SizedBox.shrink();
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    return CatchPageBody.screen(
      // The body under it brings its own room above its first section.
      pb: math.max(
        0,
        (compact
                ? GeneratedCatchLayoutTokens.sectionGapCompact
                : GeneratedCatchLayoutTokens.sectionGapWide) -
            CatchPageBody.topOf(context),
      ),
      child: CatchSection(
        children: [
          if (parts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: CatchTitleCardTokens.paddingY,
              ),
              // Marked as a row's text, so the box adds no room of its own and
              // a line under it starts where the title does.
              child: CatchRowTextLayout(
                child: CatchStack(gap: CatchStackGap.g16, children: parts),
              ),
            ),
          ...rows,
        ],
      ),
    );
  }
}
