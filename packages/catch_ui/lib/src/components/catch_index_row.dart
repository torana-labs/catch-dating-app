import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_variant.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_row_end_layout.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:catch_ui/src/components/catch_row_time_layout.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_timeline_step_scope.dart';
import 'package:catch_ui/src/foundations/catch_adaptive_platform.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_choice_ring_decoration.dart';
import 'package:catch_ui/src/primitives/catch_disclosure_icon.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The one row for lists: events, people, payments, the doors of a menu.
///
/// A [subtitle] and a [footer] stack under the title for browse rows with a
/// second line of facts and badges, such as an organiser's event list.
/// The row can lead with a [marker] dot, a [date] tile, an [icon] or a [rank],
/// with a [time] ahead of any of them. It takes a [badge] on the title line;
/// [body] copy, a [meta] line and a [progress] meter under it; and exactly one
/// [end]. [leading] (an avatar, or a CatchMarker for a ring, a number or a live
/// step) wins over [date], then [icon], [marker] and [rank].
///
/// A tappable row's hover, pressed and selected states paint one band whose
/// text stays in line with its neighbours. Inside a contained section the
/// section's clip shapes it. When the row's interaction plane is proven to
/// span its page or pane, the band runs square to both edges, like a field
/// row. Otherwise it is a tile that bleeds 12 px past the row's edges with
/// rounded corners. The [density] leaves 10, 12 or 14 above and below. The
/// enclosing [CatchSection] owns the lines between rows.
///
/// Three sizes and no more: the title and the value at its end are 17, the
/// lines under them 15 in the secondary ink. The value and the chevron sit on
/// the title's line, so the lines under it run the row's whole width; a
/// value's own detail and an unread dot end the second line. An action, an
/// answer, a switch or a stepper centers on the row instead.
///
/// The [end] never squeezes the text: it drops under it when it would take
/// more than half the width (a quarter at large text), and the title may take
/// a second line. Pressing the row paints the band under the end too; pressing
/// an action or a control leaves the row alone.
///
/// [CatchSection]: CatchSection
class CatchIndexRow extends StatelessWidget {
  const CatchIndexRow({
    super.key,
    required this.title,
    required this.onTap,
    required this.end,
    this.subtitle,
    this.footer,
    this.leading,
    this.selected = false,
    this.semanticLabel,
    this.titleStyle,
    this.titleMaxLines = 1,
    this.marker,
    this.date,
    this.meta,
    this.progress,
    this.density = CatchIndexRowSize.regular,
    this.time,
    this.icon,
    this.iconTone = CatchIndexRowTone.neutral,
    this.rank,
    this.badge,
    this.body,
    this.metaTone = CatchIndexRowTone.neutral,
    this.emphasis = CatchIndexRowEmphasis.regular,
  });

  final String title;
  final VoidCallback? onTap;

  /// The one thing the row ends in. A row that opens nothing says so.
  final CatchRowEnd end;
  final String? subtitle;
  final Widget? footer;
  final CatchRowLead? leading;
  final bool selected;
  final String? semanticLabel;
  final TextStyle? titleStyle;
  final int titleMaxLines;

  /// A tone dot before the text: what kind of attention a task needs.
  final CatchIndexRowTone? marker;
  final CatchIndexRowDate? date;

  /// A muted line under the subtitle: "6:30 AM · 32 of 40 booked".
  final String? meta;

  final CatchIndexRowProgress? progress;

  /// The room above and below the row's parts.
  final CatchIndexRowSize density;

  /// A clock time beside the title: a plan step's start. Everything under the
  /// title keeps the row's whole width. Ahead of a marker it has a column, and
  /// at large text it goes over the title.
  final String? time;

  /// A round 40 px tile with this icon, tinted by [iconTone].
  final IconData? icon;
  final CatchIndexRowTone iconTone;

  /// A place in a ranking: a team on the scoreboard.
  final int? rank;
  final CatchIndexRowBadge? badge;

  /// Longer copy that wraps under the title: a review, a message.
  final String? body;

  /// [meta] in the secondary ink, or the success ink ("Booked on Catch").
  final CatchIndexRowTone metaTone;

  final CatchIndexRowEmphasis emphasis;

  /// The width a [time] takes before a marker.
  static const double timeWidth = CatchSpacing.s16;

  /// The width a [rank] takes.
  static const double rankWidth = CatchSpacing.s7;

  /// How far a row's tile reaches past each edge when its plane does not span.
  static const double selectedBleed = CatchSpacing.s3;

  /// The band a row paints for hover, press and selection.
  static CatchRowBand bandFor(BuildContext context, double width) =>
      catchIndexRowBand(context, width, tileBleed: selectedBleed);

  /// The same for a selected row: in a box it stands in from its sides.
  static CatchRowBand _selectedBandFor(BuildContext context, double width) {
    final band = bandFor(context, width);
    return CatchFieldGeometryScope.maybeInteractionShapeOf(context) ==
            CatchFieldGeometryScopeVariant.sectionClipped
        ? (
            outsets: band.outsets - const EdgeInsets.all(CatchSpacing.s1),
            radius: BorderRadius.circular(CatchRadius.md),
          )
        : band;
  }

  /// The date tile's width; its height is [CatchSpacing.s16]. In Android's
  /// lists it is a step smaller.
  static const double dateTileWidth = 56;
  static Size _dateTileSize(BuildContext context) => usesAndroidLists(context)
      ? const Size(dateTileWidth - CatchSpacing.s1, dateTileWidth)
      : const Size(dateTileWidth, CatchSpacing.s16);

  /// Where the line sits from the start: centred under the 10 px marker, or
  /// under a marker that follows a [time].
  static const double _lineInset = CatchComponentLayout.indexRowLineInset;
  static const double _lineInsetAfterTime =
      timeWidth + CatchSpacing.s3 + _lineInset;

  /// The height of the title's first line, which a timeline marker centres
  /// on.
  double _titleLineHeight(BuildContext context) {
    final style =
        titleStyle ??
        CatchTextVariant.titleRow.style(
          CatchRootScope.sizeClassOf(context),
          register: CatchRootScope.registerOf(context),
          inList: true,
        );
    final size = style.fontSize ?? CatchSpacing.s4;
    return MediaQuery.textScalerOf(context).scale(size) * (style.height ?? 1);
  }

  /// The height of a lead of known size (an avatar or a tile), or null.
  double? _leadExtent(BuildContext context) {
    final leading = this.leading;
    if (leading != null) return leading.leadExtent;
    if (time != null) return null;
    if (date != null) return _dateTileSize(context).height;
    return icon != null ? GeneratedCatchSizeTokens.avatarMd : null;
  }

  /// A row always sits in a box. A list's section draws one for all of
  /// its rows; a row on its own, between two fields, draws its own. It keeps
  /// its own layer, so a press or a moving switch paints this row alone.
  @override
  Widget build(BuildContext context) {
    final row = Builder(
      builder: (context) {
        final t = CatchTokens.of(context);
        final sizeClass = CatchRootScope.sizeClassOf(context);
        final subtitleText = subtitle?.trim();
        final hasSubtitle = subtitleText != null && subtitleText.isNotEmpty;
        final metaText = meta?.trim();
        final hasMeta = metaText != null && metaText.isNotEmpty;
        final bodyText = body?.trim();
        final hasBody = bodyText != null && bodyText.isNotEmpty;
        final progress = this.progress;
        final end = this.end;
        assert(
          end is! CatchRowEndNone || onTap == null,
          'A row that opens something ends in CatchRowEnd.opens().',
        );
        final chip = switch (end) {
          final CatchRowEndAction action => action,
          _ => null,
        };
        final badge = this.badge;
        final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
        // The title wraps before it is cut, and at large text is never cut: an
        // ellipsis with no line limit would cut line one.
        final titleLines = largeText
            ? null
            : titleMaxLines < 2
            ? 2
            : titleMaxLines;
        final titleOverflow = titleLines == null ? null : TextOverflow.ellipsis;
        // Every row title reads at the system row size, 17 px semibold; a
        // caller's titleStyle still wins.
        final base = CatchTextVariant.titleRow.style(
          sizeClass,
          register: CatchRootScope.registerOf(context),
          inList: true,
        );
        // Android centers the value on the row instead of ending the title's line.
        final android = usesAndroidLists(context);
        final titleText = Text(
          title,
          maxLines: titleLines,
          overflow: titleOverflow,
          style:
              titleStyle ??
              switch (emphasis) {
                CatchIndexRowEmphasis.regular => base,
                CatchIndexRowEmphasis.unread => base.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                CatchIndexRowEmphasis.done => base.copyWith(
                  color: t.ink2,
                  fontWeight: FontWeight.w400,
                ),
              },
        );
        final Widget titleLine;
        if (badge != null) {
          final badgeChip = CatchBadge(
            label: badge.label,
            tone: badge.tone,
            icon: badge.icon,
            format: badge.format,
            emphasis: badge.emphasis,
            dot: badge.dot,
          );
          // The badge moves under the title before it cuts it, and always at large
          // text.
          titleLine = largeText
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: CatchSpacing.s1,
                  children: [titleText, badgeChip],
                )
              : Wrap(
                  spacing: CatchSpacing.s2,
                  runSpacing: CatchSpacing.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [titleText, badgeChip],
                );
        } else {
          titleLine = titleText;
        }
        // The meter runs the text's whole width under the end, so the meters of a
        // list start and stop together whatever each row ends in.
        final meter = progress == null
            ? null
            : Semantics(
                label: progress.label,
                value: '${progress.value} / ${progress.max}',
                child: ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(CatchRadius.pill),
                    child: SizedBox(
                      width: double.infinity,
                      height: GeneratedCatchStrokeTokens.meterMd,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: t.track),
                        child: FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: (progress.value / progress.max)
                              .clamp(0, 1)
                              .toDouble(),
                          child: ColoredBox(color: t.primary),
                        ),
                      ),
                    ),
                  ),
                ),
              );
        final footer = this.footer;
        final foot = meter == null || footer == null
            ? meter ?? footer
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: CatchSpacing.micro6,
                children: [meter, footer],
              );
        final stacked =
            hasSubtitle ||
            footer != null ||
            hasMeta ||
            hasBody ||
            progress != null;
        final under = <Widget>[
          if (hasSubtitle)
            CatchText(
              subtitleText,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
              // Two lines, then an ellipsis; large text keeps every word.
              // A setting's line explains its switch, so it gets a third line.
              maxLines: largeText
                  ? null
                  : end is CatchRowEndControl
                  ? 3
                  : 2,
            ),
          if (hasBody) CatchText(bodyText),
          if (hasMeta)
            CatchText(
              metaText,
              variant: CatchTextVariant.bodySmall,
              tone: metaTone.textTone,
            ),
        ];
        final main = leading ?? _leadPart(context, t);
        final time = this.time;
        // Large text has no room for a column of times: each goes over its title.
        final timeAhead = time != null && main != null && !largeText;
        final markerLead = !timeAhead
            ? main
            : CatchRowTimeLayout.ahead(time, width: timeWidth, child: main);
        // The lead sits on the title's first line: a shorter lead centres on it,
        // a taller one meets the title's top, so a timeline meets its markers.
        final joinsNext = CatchTimelineStepScope.joinsNextOf(context);
        final onTimeline = joinsNext != null;
        final titleLineHeight = _titleLineHeight(context);
        // A rank, display text on rows of one line, centres against the copy.
        final rankLead =
            leading == null &&
            time == null &&
            date == null &&
            icon == null &&
            marker == null &&
            rank != null;
        final lead = markerLead == null || rankLead
            ? markerLead
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: titleLineHeight),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: markerLead,
                ),
              );
        final endValue = end is CatchRowEndValue ? end : null;
        final endText = endValue?.text?.trim() ?? '';
        final endDetail = endValue?.detail?.trim() ?? '';
        final valueText = endText.isEmpty
            ? null
            : Text(
                endText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: CatchTextStyles.rowValue(
                  context,
                  color: endValue!.tone.textTone.color(t),
                ),
              );
        // An unread row carries the drawings' coral dot under its value. A badge
        // already says it, with how many.
        final unreadDot =
            emphasis == CatchIndexRowEmphasis.unread && badge == null
            ? SizedBox.square(
                key: const ValueKey<String>('catch-index-row-unread-dot'),
                dimension: CatchSpacing.micro10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.formatRun,
                    shape: BoxShape.circle,
                  ),
                ),
              )
            : null;
        final valueBadge = switch (endValue?.badge) {
          null => null,
          final badge => CatchBadge(
            label: badge.label,
            tone: badge.tone,
            icon: badge.icon,
            format: badge.format,
            emphasis: badge.emphasis,
            dot: badge.dot,
          ),
        };
        final detailText = endDetail.isEmpty
            ? null
            : CatchText(
                endDetail,
                variant: CatchTextVariant.bodySmall,
                tone: endValue!.detailTone.textTone,
                align: TextAlign.end,
              );
        final parts = [?valueText ?? valueBadge, ?detailText, ?unreadDot];
        // The first part ends the title's line and the rest end the line under it;
        // with no line under the title they stack at the row's end.
        final titleEnd = parts.isEmpty
            ? null
            : !android && under.isNotEmpty || parts.length == 1
            ? parts.first
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: unreadDot == null
                    ? CatchSpacing.micro2
                    : CatchSpacing.micro6,
                children: parts,
              );
        final lineEnd = android || under.isEmpty
            ? const <Widget>[]
            : parts.skip(1).toList();
        // An action or a control sits beside the text, or under it where it would
        // squeeze it.
        final Widget? side;
        if (chip != null) {
          side = Listener(
            onPointerDown: CatchRowPressSurface.shieldPress,
            child: CatchButton.row(
              key: chip.key,
              label: chip.label,
              semanticsLabel: chip.semanticLabel,
              onPressed: chip.onPressed,
              status: chip.busy
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
            ),
          );
        } else if (end is CatchRowEndControl) {
          side = Listener(
            onPointerDown: CatchRowPressSurface.shieldPress,
            child: end.control,
          );
        } else if (end is CatchRowEndRing) {
          side = SizedBox.square(
            dimension: CatchIconSize.row,
            child: DecoratedBox(
              decoration: catchChoiceRingDecoration(t, chosen: end.chosen),
            ),
          );
        } else {
          side = android ? titleEnd : null;
        }
        // Beside large text a wide end would break the title inside a word, so it
        // drops sooner, as it does in a field row.
        final endShare = largeText ? 0.25 : 0.5;
        final titleWithEnd = CatchRowEndLayout.line(
          body: titleLine,
          trailing: android ? null : titleEnd,
          endShare: endShare,
          // A badge may take its own line, so only a bare title keeps the value
          // from wrapping it.
          keepsText: badge == null,
          singleLineWidth: badge != null || titleEnd == null
              ? null
              : catchIndexRowTitleWidth(context, title, titleStyle),
          // A badge or a dot centers on the title's line; a value starts on it.
          endLine: valueText == null && parts.length == 1 && detailText == null
              ? titleLineHeight
              : null,
        );
        final Widget? chevron = switch (end) {
          CatchRowEndOpens(busy: true) => CatchLoadingIndicator.inline(
            color: t.ink2,
          ),
          _ when !CatchDisclosureIcon.shownIn(context) => null,
          // It keeps its arrow while it can't be pressed, so a save in
          // progress doesn't move the row.
          CatchRowEndOpens() => const CatchDisclosureIcon(),
          CatchRowEndValue() when onTap != null => const CatchDisclosureIcon(),
          _ => null,
        };
        // The chevron keeps the far edge of the title's line whatever the value
        // does.
        final titleAndEnd = chevron == null
            ? titleWithEnd
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: titleEnd == null ? CatchSpacing.s3 : CatchSpacing.s1,
                children: [
                  Expanded(child: titleWithEnd),
                  SizedBox(
                    height: titleLineHeight,
                    child: Center(widthFactor: 1, child: chevron),
                  ),
                ],
              );
        final firstLine = time == null || timeAhead
            ? titleAndEnd
            : CatchRowTimeLayout.onTitle(
                time,
                lineHeight: titleLineHeight,
                title: titleAndEnd,
              );
        final copy = CatchRowTextLayout(
          child: under.isEmpty
              ? firstLine
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: CatchSpacing.micro2,
                  children: [
                    firstLine,
                    CatchRowEndLayout.line(
                      body: under.first,
                      endShare: endShare,
                      trailing: switch (lineEnd) {
                        [] => null,
                        [final only] => only,
                        _ => Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: CatchSpacing.s2,
                          children: lineEnd,
                        ),
                      },
                    ),
                    ...under.skip(1),
                  ],
                ),
        );
        // Copy shorter than a lead of known height centres against it.
        final leadExtent = _leadExtent(context);
        final leadCopy = leadExtent == null || leadExtent <= titleLineHeight
            ? copy
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: leadExtent),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: copy,
                ),
              );
        final pad = switch (density) {
          CatchIndexRowSize.compact => CatchSpacing.micro10,
          CatchIndexRowSize.regular => CatchSpacing.s3,
          CatchIndexRowSize.roomy => CatchSpacing.micro14,
        };
        final label =
            semanticLabel ??
            [
              ?time,
              title,
              ?badge?.label,
              if (hasSubtitle) subtitleText,
              if (hasBody) bodyText,
              if (hasMeta) metaText,
              if (endText.isNotEmpty) endText,
              ?endValue?.badge?.label,
              if (endDetail.isNotEmpty) endDetail,
            ].join(', ');
        final separateEnd = chip != null || end is CatchRowEndControl;
        // The row reads as one node; a chip or a control keeps its own beside it.
        final row = Row(
          crossAxisAlignment: hasBody || (onTimeline && lead != null)
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Expanded(
              child: CatchRowEndLayout(
                padding: pad,
                leadGap: android ? CatchSpacing.s4 : CatchSpacing.s3,
                endGap: CatchSpacing.s3,
                stackGap: CatchSpacing.s1,
                footerGap: CatchSpacing.micro6,
                leadAlign: rankLead
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                endAlign: hasBody && chip == null
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                singleLineWidth: side == null || stacked || badge != null
                    ? null
                    : catchIndexRowTitleWidth(context, title, titleStyle) +
                          (time == null || main != null
                              ? 0
                              : CatchRowTimeLayout.widthOnTitle(context, time)),
                endSlack: chip != null
                    ? CatchButton.rowTargetSlackOf(context)
                    : 0,
                endShare: endShare,
                leading: lead == null || !separateEnd
                    ? lead
                    : ExcludeSemantics(child: lead),
                body: separateEnd
                    ? Semantics(
                        button: onTap != null,
                        // Only to read beside a control that works is not
                        // "disabled"; the control says so itself when it is.
                        enabled: onTap == null ? null : true,
                        selected: selected,
                        label: label,
                        onTap: onTap,
                        child: ExcludeSemantics(child: leadCopy),
                      )
                    : leadCopy,
                trailing: side,
                footer: foot,
              ),
            ),
          ],
        );
        final surface = CatchRowPressSurface(
          onTap: onTap,
          semantics: separateEnd
              ? CatchRowPressSurfaceMode.none
              : CatchRowPressSurfaceMode.focus,
          // The pick is a tile inside its box, so the first and the last row
          // leave the box its corners.
          bandBuilder: selected ? _selectedBandFor : bandFor,
          selectedColor: selected ? t.nested : null,
          child: row,
        );
        final ring = end is CatchRowEndRing ? end : null;
        final result = separateEnd
            ? surface
            : Semantics(
                button: onTap != null,
                enabled: onTap != null,
                selected: ring == null ? selected : null,
                checked: ring?.chosen,
                inMutuallyExclusiveGroup: ring == null ? null : true,
                label: label,
                onTap: onTap,
                child: ExcludeSemantics(
                  child: Opacity(
                    // Fading means "you cannot have this". What is chosen is
                    // what holds, also when it cannot change, so it never
                    // fades.
                    opacity: ring != null && !ring.chosen && onTap == null
                        ? CatchOpacity.disabledControl
                        : CatchOpacity.visible,
                    child: surface,
                  ),
                ),
              );
        if (joinsNext != true) return result;
        // The marker's top within the row's padding, centred on the title line;
        // the next row, a step of the same kind, puts its marker at the same
        // height, so the line runs 3 px clear of both.
        final markerTop =
            (_titleLineHeight(context) - CatchSpacing.micro10) / 2;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            result,
            PositionedDirectional(
              start: timeAhead ? _lineInsetAfterTime : _lineInset,
              top: pad + markerTop + CatchSpacing.micro10 + CatchSpacing.micro3,
              bottom: -(pad + markerTop - CatchSpacing.micro3),
              width: CatchStroke.focusRing,
              child: DecoratedBox(
                key: const ValueKey('catch-index-row-timeline-line'),
                decoration: BoxDecoration(
                  color: t.line,
                  borderRadius: BorderRadius.circular(CatchStroke.hairline),
                ),
              ),
            ),
          ],
        );
      },
    );
    return RepaintBoundary(
      child: CatchBoxScope.of(context) ? row : CatchSectionSurface(child: row),
    );
  }

  /// The leading part the row draws itself: the date tile, the icon tile,
  /// the marker dot or the rank, in that order.
  Widget? _leadPart(BuildContext context, CatchTokens t) {
    final date = this.date;
    if (date != null) {
      final format = date.format;
      final tile = _dateTileSize(context);
      // Large text grows the tile's height.
      return ConstrainedBox(
        constraints: BoxConstraints.tightFor(
          width: tile.width,
        ).copyWith(minHeight: tile.height),
        child: DecoratedBox(
          decoration: BoxDecoration(
            // A date with no format shows as a hole in the box it sits in.
            color:
                format?.accent ??
                (CatchBoxScope.of(context) ? t.ground : t.tile),
            borderRadius: BorderRadius.circular(CatchRadius.sm),
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: format?.ink ?? t.ink),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              spacing: CatchSpacing.micro2,
              children: [
                // One word each: at large text they shrink to the tile
                // instead of breaking ("Se / p").
                for (final part in [
                  if (date.icon case final icon?)
                    Icon(
                      icon,
                      size: CatchIconSize.control,
                      color: format?.ink ?? t.ink,
                    )
                  else ...[
                    CatchText(date.day, variant: CatchTextVariant.labelBadge),
                    CatchText(
                      date.date,
                      variant: CatchTextVariant.displaySm,
                      numeric: true,
                    ),
                  ],
                ])
                  FittedBox(fit: BoxFit.scaleDown, child: part),
              ],
            ),
          ),
        ),
      );
    }
    final icon = this.icon;
    if (icon != null) {
      final ground = CatchRootScope.groundOf(context);
      return SizedBox.square(
        dimension: GeneratedCatchSizeTokens.avatarMd,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: switch (iconTone) {
              CatchIndexRowTone.neutral => catchGroundFill(t, ground),
              CatchIndexRowTone.success => t.tintMint,
              CatchIndexRowTone.warning => t.tintYellow,
              CatchIndexRowTone.danger => t.tintCoral,
              CatchIndexRowTone.info => t.tintIndigo,
            },
          ),
          child: Icon(icon, size: CatchIconSize.control, color: t.ink),
        ),
      );
    }
    final marker = this.marker;
    if (marker != null) {
      return SizedBox.square(
        dimension: CatchSpacing.micro10,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: switch (marker) {
              CatchIndexRowTone.neutral => t.ink3,
              CatchIndexRowTone.success => t.formatCourts,
              CatchIndexRowTone.warning => t.formatGames,
              CatchIndexRowTone.danger => t.formatRun,
              CatchIndexRowTone.info => t.indigo,
            },
          ),
        ),
      );
    }
    final rank = this.rank;
    if (rank != null) {
      return SizedBox(
        width: rankWidth,
        child: CatchText(
          '$rank',
          variant: CatchTextVariant.displaySm,
          numeric: true,
          align: TextAlign.center,
        ),
      );
    }
    return null;
  }
}
