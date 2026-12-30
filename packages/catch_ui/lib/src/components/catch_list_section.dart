import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_baseline_overhang_layout.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_divided_field_interaction_scope.dart';
import 'package:catch_ui/src/components/catch_divided_field_interaction_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_variant.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_step_rows_layout.dart';
import 'package:catch_ui/src/foundations/catch_adaptive_platform.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_disclosure_icon.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Where the lines of a system section go: between its rows, also under the
/// last row, or nowhere (a row of stats, a map, form fields, a timeline).
/// [spaced] draws none and sets the children 12 px apart: separate cards, each
/// with its own box, such as choice cards.
enum CatchSectionPlacement { between, all, none, spaced }

/// What a section sits on. [plain] is what almost every section uses: it boxes
/// its rows, under a heading that lines up with their text, so a page never
/// mixes boxed and loose rows; one that already sits in a box draws no second
/// one.
/// Children with a shape of their own (tiles, options, a map: [dividers] none
/// or spaced) and outlined fields keep it. [menu] is that same box, named for a
/// menu such as Settings. [tile] sets the whole section, heading
/// too, in the filled block, for one small form that repeats down a page (each
/// imported guest, each profile question).
enum CatchSectionVariant { plain, tile, menu }

/// The quiet action at the end of a section's title: "All events", "Insights".
@immutable
class CatchSectionAction {
  const CatchSectionAction({required this.label, this.onPressed})
    : opens = false;

  /// A link that goes somewhere, so it reads in the secondary ink and ends in
  /// a chevron, as a row that opens does. Use the plain constructor for
  /// something the section does in place: New, Edit, Refresh.
  const CatchSectionAction.opens({required this.label, this.onPressed})
    : opens = true;

  final String label;

  /// Null disables the action.
  final VoidCallback? onPressed;

  /// Whether it goes to another screen.
  final bool opens;
}

/// The system Section's layout, which `CatchSection` places; product code
/// calls that.
///
/// The section title, with the [action] as a quiet link or else the
/// [note] as muted text at its end, sits 8 px above the rows. The section owns
/// the lines between rows ([dividers]), so system `CatchIndexRow` rows draw
/// none of their own. With no [children] it shows the [empty] copy, or only
/// its title when there is none. A [kicker] sits over the title in the
/// muted label voice, as the system SectionHeader draws it. With no title,
/// the kicker alone is the section's small grey label: a group inside a
/// screen, such as "Arriving" on live Needs.
///
/// A [timeline] joins the rows' leading markers with a 2 px line, run of show
/// style; put it on a section with no [dividers]. Each [CatchIndexRow] draws
/// its own stretch of the line, so rows may be wrapped in feature widgets.
/// [columns] flows the rows down into 2 or 3 columns 24 px apart (a
/// scoreboard), which separate the rows instead of lines, and folds back to
/// one column on compact windows.
///
/// The page owns the side margin and the section adds none, so its title, rows
/// and fields share the page's edge. A field that draws its own edge, such as
/// an outlined box, gets no line beside it. [footer] is support text or a
/// control under the rows.
///
/// A long list (a wedding's guests) builds its rows in steps as the page
/// scrolls toward them, so opening it and changing it stay quick.
class CatchListSection extends StatelessWidget {
  const CatchListSection({
    super.key,
    required this.children,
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
  }) : assert(columns == null || columns == 2 || columns == 3);

  final List<Widget> children;
  final String? title;

  /// A muted line over the title: "Each person gets at most one a week".
  /// Without a title, the section's small label.
  final String? kicker;

  /// Muted text at the end of the title: "3 before doors".
  final String? note;
  final CatchSectionAction? action;
  final CatchSectionPlacement dividers;

  /// The copy shown instead of the rows when there are none.
  final String? empty;
  final bool timeline;
  final int? columns;
  final CatchSectionVariant container;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    // Inside a tile the section reads the tile's own context.
    final section = Builder(
      builder: (context) {
        final title = this.title;
        final empty = switch (this.empty) {
          null => null,
          final copy => CatchText(
            copy,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        };
        final columns = this.columns;
        final split =
            columns != null &&
            CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact;
        final rows = timeline ? _joined() : children;
        final spaced = dividers == CatchSectionPlacement.spaced;
        final perColumn = split ? (rows.length / columns).ceil() : rows.length;
        // The kicker over the title, with the action or note on the title's
        // baseline. At large text the action takes its own line under the title,
        // so the title wraps only between words.
        Widget? header;
        if (title == null && kicker != null) {
          header = Semantics(
            header: true,
            child: CatchText(
              kicker!,
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
            ),
          );
        }
        if (title != null) {
          final kicker = this.kicker;
          final action = this.action;
          final note = this.note;
          final heading = Semantics(
            header: true,
            child: CatchText(title, variant: CatchTextVariant.sectionTitle),
          );
          final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
          final linkStyle = CatchTextStyles.sectionAction(context);
          final Widget titleLine = action == null && note == null
              ? heading
              : CatchOverhangFitLayout(
                  builder: (context, constraints) {
                    final titleWidth = CatchText.lineWidth(
                      context,
                      title,
                      CatchTextVariant.sectionTitle,
                    );
                    final endWidth = action == null
                        ? CatchText.lineWidth(
                            context,
                            note!,
                            CatchTextVariant.labelKicker,
                          )
                        : catchIndexRowTitleWidth(
                                context,
                                action.label,
                                linkStyle,
                              ) +
                              (action.opens &&
                                      CatchDisclosureIcon.shownIn(context)
                                  ? CatchSpacing.s1 + CatchDisclosureIcon.width
                                  : 0);
                    // The end drops under the title before it squeezes it. A
                    // link of up to half the line may sit beside a title that
                    // wraps, except at large text.
                    final fits =
                        titleWidth + CatchSpacing.s3 + endWidth <=
                        constraints.maxWidth;
                    final drops =
                        largeText ||
                        !(fits ||
                            action != null &&
                                endWidth <= constraints.maxWidth / 2);
                    // The section's link reads at the row title's size in
                    // regular weight: gray with a chevron when it goes
                    // somewhere, ink when it does something here. On the
                    // title's line it ends at the section's edge, in line with
                    // the rows under it, so all of its side padding sits on the
                    // title's side and the target keeps its width.
                    final button = action == null
                        ? null
                        : CatchButton.text(
                            label: action.label,
                            onPressed: action.onPressed,
                            // Android has no chevron to say it opens, so the
                            // ink does.
                            tone:
                                action.opens &&
                                    CatchDisclosureIcon.shownIn(context)
                                ? CatchButtonTone.neutral
                                : CatchButtonTone.primary,
                            trailing:
                                action.opens &&
                                    CatchDisclosureIcon.shownIn(context)
                                ? const CatchDisclosureIcon()
                                : null,
                            leadingGap: CatchSpacing.s1,
                            textStyle: linkStyle,
                            padding: drops
                                ? const EdgeInsets.symmetric(
                                    horizontal: CatchButtonTokens.smallPaddingX,
                                  )
                                : EdgeInsetsDirectional.only(
                                    // Tight against a long title, the
                                    // target gives up room first.
                                    start: fits
                                        ? math.min(
                                            CatchButtonTokens.smallPaddingX * 2,
                                            constraints.maxWidth -
                                                titleWidth -
                                                endWidth,
                                          )
                                        : CatchButtonTokens.smallPaddingX * 2,
                                  ),
                            minimumSize: const Size(
                              0,
                              CatchButtonTokens.smallHeight,
                            ),
                          );
                    if (drops) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: CatchSpacing.s1,
                        children: [
                          heading,
                          if (button != null)
                            // Moved back by its own leading padding, so its
                            // label lines up with the title; its target extends
                            // outward instead.
                            Transform.translate(
                              offset: Offset(
                                Directionality.of(context) == TextDirection.rtl
                                    ? CatchButtonTokens.smallPaddingX
                                    : -CatchButtonTokens.smallPaddingX,
                                0,
                              ),
                              child: button,
                            )
                          else
                            // On a line of its own a note is a sentence, so it
                            // reads as one.
                            CatchText(
                              note!,
                              variant: CatchTextVariant.bodySmall,
                              tone: CatchTextTone.secondary,
                            ),
                        ],
                      );
                    }
                    return CatchOverhangStack(
                      direction: Axis.horizontal,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      spacing: button == null ? CatchSpacing.s3 : 0,
                      children: [
                        Expanded(child: heading),
                        if (button != null)
                          // The label sits on the title's baseline. Its 48 px
                          // target overhangs the title line instead of making
                          // it taller, so a section with a link starts where
                          // any other section does.
                          CatchBaselineOverhangLayout(child: button)
                        else
                          CatchText(
                            note!,
                            variant: CatchTextVariant.labelKicker,
                            tone: CatchTextTone.secondary,
                          ),
                      ],
                    );
                  },
                );
          header = kicker == null
              ? titleLine
              : CatchOverhangStack(
                  direction: Axis.vertical,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: CatchSpacing.s1,
                  children: [
                    CatchText(
                      kicker,
                      variant: CatchTextVariant.labelKicker,
                      tone: CatchTextTone.secondary,
                    ),
                    titleLine,
                  ],
                );
        }
        // Text brings no shape, whatever the section says about its rows.
        final own =
            dividers == CatchSectionPlacement.spaced ||
            dividers == CatchSectionPlacement.none &&
                !timeline &&
                !children.every((child) => child is CatchText);
        // Outlined fields already have their shape, and their labels start on
        // the page's edge, so their heading does too.
        final fields =
            children.any(CatchStepRowsLayout.isOutlinedField) &&
            (own || children.every(CatchStepRowsLayout.drawsEdge));
        final grouped =
            !fields &&
            !CatchBoxScope.of(context) &&
            switch (container) {
              CatchSectionVariant.menu || CatchSectionVariant.plain => true,
              CatchSectionVariant.tile => false,
            };
        // Tiles, options and maps bring their own boxes, so only their heading
        // moves in line with the others.
        final boxed = grouped && !own;
        // Android gives each row its own piece. A timeline's line and a list
        // in columns need one box to run through.
        final pieces =
            boxed && !timeline && !split && usesAndroidLists(context);
        Widget inBox(Widget child) =>
            boxed && !pieces ? CatchSectionSurface(child: child) : child;
        final list = CatchStepRowsLayout(
          dividers: columns != null && !spaced
              ? CatchSectionPlacement.none
              : dividers,
          pieces: pieces,
          children: rows,
        );
        // The page or tile already sets the margin, so a field adds none.
        return CatchFieldGeometryScope(
          gutterOwnership: CatchFieldGeometryScopeMode.container,
          interactionShape:
              container == CatchSectionVariant.plain &&
                  CatchDividedFieldInteractionScope.interactionOf(context) ==
                      CatchDividedFieldInteractionScopeMode.fullBleed
              ? CatchFieldGeometryScopeVariant.fullBleedBand
              : CatchFieldGeometryScopeVariant.roundedTile,
          child: CatchOverhangStack(
            direction: Axis.vertical,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (header != null)
                // Spacers, not padding: padding would cut off the part of
                // the action's target that overhangs the title's line.
                if (grouped)
                  CatchOverhangStack(
                    direction: Axis.horizontal,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(width: CatchSectionSurface.inset),
                      Expanded(child: header),
                      const SizedBox(width: CatchSectionSurface.inset),
                    ],
                  )
                else
                  header,
              if (children.isEmpty && empty != null)
                if (grouped)
                  Padding(
                    padding: EdgeInsets.only(
                      top: header == null ? 0 : CatchSpacing.s2,
                    ),
                    child: CatchSectionSurface(child: empty),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: CatchSpacing.s3,
                    ),
                    child: empty,
                  )
              else if (rows.isNotEmpty)
                CatchSectionContentLayout(
                  gap: header == null ? 0 : CatchSpacing.s2,
                  child: inBox(
                    split
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: CatchSpacing.s6,
                            children: [
                              for (
                                var start = 0;
                                start < rows.length;
                                start += perColumn
                              )
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    spacing: spaced
                                        ? CatchStepRowsLayout.cardGap
                                        : 0,
                                    children: rows.sublist(
                                      start,
                                      (start + perColumn).clamp(0, rows.length),
                                    ),
                                  ),
                                ),
                            ],
                          )
                        : list,
                  ),
                ),
              if (footer case final footer?)
                Padding(
                  // In line with the text in the box, as the heading is.
                  padding: EdgeInsets.fromLTRB(
                    grouped ? CatchSectionSurface.inset : 0,
                    CatchSpacing.s2,
                    grouped ? CatchSectionSurface.inset : 0,
                    0,
                  ),
                  child: footer,
                ),
            ],
          ),
        );
      },
    );
    return switch (container) {
      CatchSectionVariant.plain || CatchSectionVariant.menu => section,
      CatchSectionVariant.tile => CatchSurface(child: section),
    };
  }

  /// Each row marked as a timeline step; all but the last draw the line
  /// down to the next marker.
  List<Widget> _joined() => [
    for (var index = 0; index < children.length; index++)
      CatchTimelineStepScope(
        joinsNext: index < children.length - 1,
        child: children[index],
      ),
  ];
}
