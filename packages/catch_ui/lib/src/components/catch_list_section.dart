import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_baseline_overhang_layout.dart';
import 'package:catch_ui/src/components/catch_divided_field_interaction_scope.dart';
import 'package:catch_ui/src/components/catch_divided_field_interaction_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_variant.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_section_action.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/components/catch_section_header.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_step_rows_layout.dart';
import 'package:catch_ui/src/foundations/catch_adaptive_platform.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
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

/// The system Section's layout, which `CatchSection` places; product code
/// calls that.
///
/// The section title, with the [action] at its end, sits 8 px above the rows. The section owns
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
/// A long list (a wedding's guests) builds its rows a screen at a time as the
/// page scrolls toward them, so opening it and changing it stay quick.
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

  /// A fact at the end of the title, as [CatchSectionAction.fact] says it; an
  /// [action] wins over it.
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
          final titleLine = CatchSectionHeader(
            title,
            variant: CatchTextVariant.sectionTitle,
            action: switch ((action, note)) {
              (final action?, _) => action,
              (null, final note?) => CatchSectionAction.fact(note),
              (null, null) => null,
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
          dividers: split && !spaced ? CatchSectionPlacement.none : dividers,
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
