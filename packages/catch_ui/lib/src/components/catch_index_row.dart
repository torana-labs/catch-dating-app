import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_row_end_layout.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Canonical hairline index row for compact directories and browse lists.
///
/// A [subtitle] and a [footer] stack under the title for browse rows that
/// carry a second fact line and badges, such as an organiser's event list.
///
/// The system list row adds a [marker] dot, a [date] tile, a leading [icon]
/// or a [rank] before the text, with a [time] ahead of any of them; a
/// [badge] on the title line; [body] copy, a [meta] line and a
/// [progress] meter under it; and exactly one [end]. [leading] (an avatar, a
/// CatchMarker for a ring, a number or a live step) wins over [date], then
/// [icon], [marker] and [rank].
///
/// A tappable row's hover, pressed and selected states paint one band whose
/// text stays in line with its neighbours. Inside a contained section the
/// section's clip shapes it. When the row's interaction plane is proven to
/// span its page or pane, the band runs square to both edges, like a field
/// row. Otherwise it is a tile that bleeds 12 px past the row's edges with
/// rounded corners. Without a [density] the row keeps the
/// 66 px minimum and draws its own bottom hairline. With one it is the
/// system row: 10, 12 or 14 above and below, no minimum and no line of its
/// own, because the enclosing [CatchSection] owns the lines between rows.
///
/// The [end] never squeezes the text: it drops under it when it would take
/// more than half the width (a quarter at large text), and the title may take a second line. Pressing
/// the row paints the band under the end too; pressing an action or a control
/// leaves the row alone.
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
    this.density,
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
  final Widget? leading;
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

  /// Null keeps the hairline index row; a size selects the system row.
  final CatchIndexRowSize? density;

  /// A clock time ahead of the leading part: a plan step's start.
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

  /// The width a [time] takes before the leading part.
  static const double timeWidth = CatchSpacing.s10;

  /// The width a [rank] takes.
  static const double rankWidth = CatchSpacing.s7;

  /// How far a row's rounded tile reaches past each edge when its plane
  /// does not span the page or pane.
  static const double selectedBleed = CatchSpacing.s3;

  /// The band a row paints for hover, press and selection.
  static CatchRowBand bandFor(BuildContext context, double width) =>
      catchIndexRowBand(context, width, tileBleed: selectedBleed);

  /// The date tile's width; its height is [CatchSpacing.s16].
  static const double dateTileWidth = 56;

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
        CatchTextVariant.titleRow.style(CatchRootScope.sizeClassOf(context));
    final size = style.fontSize ?? CatchSpacing.s4;
    return MediaQuery.textScalerOf(context).scale(size) * (style.height ?? 1);
  }

  /// The height of a lead of known size (an avatar or a tile), or null.
  double? _leadExtent() {
    final leading = this.leading;
    if (leading != null) return leading is CatchAvatar ? leading.size : null;
    if (time != null) return null;
    if (date != null) return CatchSpacing.s16;
    return icon != null ? GeneratedCatchSizeTokens.avatarMd : null;
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final density = this.density;
    final system = density != null;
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
    // Every row title reads at the system row size, 16 px semibold, as the
    // system ListRow draws it; a caller's titleStyle still wins.
    final base = CatchTextVariant.titleRow.style(sizeClass);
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
    final lineGap = system ? gapH3 : gapH2;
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
        hasSubtitle || footer != null || hasMeta || hasBody || progress != null;
    final copy = !stacked
        ? titleLine
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              titleLine,
              if (hasSubtitle) ...[
                lineGap,
                if (system)
                  CatchText(
                    subtitleText,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                    // Two lines, then an ellipsis; large text keeps every word.
                    maxLines: largeText ? null : 2,
                  )
                else
                  Text(
                    subtitleText,
                    maxLines: largeText ? null : 2,
                    overflow: largeText ? null : TextOverflow.ellipsis,
                    style: CatchTextStyles.supporting(context, color: t.ink2),
                  ),
              ],
              if (hasBody) ...[lineGap, CatchText(bodyText)],
              if (hasMeta) ...[
                lineGap,
                CatchText(
                  metaText,
                  variant: CatchTextVariant.bodyMeta,
                  tone: metaTone == CatchIndexRowTone.neutral
                      ? CatchTextTone.secondary
                      : metaTone.textTone,
                ),
              ],
            ],
          );
    final main = leading ?? _leadPart(context, t);
    final time = this.time;
    final timeText = time == null
        ? null
        : SizedBox(
            width: timeWidth,
            // A time a hair wider than its column shrinks to fit instead of
            // ending in "…" ("10:0…").
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: CatchText(
                time,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
                numeric: true,
                maxLines: 1,
              ),
            ),
          );
    final markerLead = timeText != null && main != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CatchSpacing.s3,
            children: [timeText, main],
          )
        : timeText ?? main;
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
    // Copy shorter than a lead of known height centres against it.
    final leadExtent = _leadExtent();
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
    final endValue = end is CatchRowEndValue ? end : null;
    final endText = endValue?.text?.trim() ?? '';
    final endDetail = endValue?.detail?.trim() ?? '';
    final valueText = endText.isEmpty
        ? null
        : CatchText(
            endText,
            tone: endValue!.tone.textTone,
            numeric: true,
            maxLines: 2,
          );
    // An unread row carries the drawings' coral dot under its value.
    final unreadDot = emphasis == CatchIndexRowEmphasis.unread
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
    final valueParts = <Widget>[
      ?valueText,
      if (endValue?.badge case final badge?)
        CatchBadge(
          label: badge.label,
          tone: badge.tone,
          icon: badge.icon,
          format: badge.format,
          emphasis: badge.emphasis,
          dot: badge.dot,
        ),
      if (endDetail.isNotEmpty)
        CatchText(
          endDetail,
          variant: CatchTextVariant.bodyMeta,
          tone: endValue!.detailTone.textTone,
        ),
      ?unreadDot,
    ];
    final valueStack = valueParts.isEmpty
        ? null
        : valueParts.length == 1
        ? valueParts.single
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: unreadDot == null
                ? CatchSpacing.micro2
                : CatchSpacing.micro6,
            children: valueParts,
          );
    // What sits beside the text, or under it where it would squeeze it.
    final Widget? side;
    if (chip != null) {
      side = Listener(
        onPointerDown: CatchRowPressSurface.shieldPress,
        child: CatchButton.row(
          key: chip.key,
          label: chip.label,
          semanticsLabel: chip.semanticLabel,
          onPressed: chip.onPressed,
        ),
      );
    } else if (end is CatchRowEndControl) {
      side = Listener(
        onPointerDown: CatchRowPressSurface.shieldPress,
        child: switch (end.controls) {
          [final control] => control,
          final chips => Wrap(
            spacing: CatchSpacing.s2,
            runSpacing: CatchSpacing.s2,
            children: chips,
          ),
        },
      );
    } else {
      side = valueStack;
    }
    // What keeps the row's far edge whatever happens to the text.
    final edge = <Widget>[
      if (side != valueStack) ?valueStack,
      if (end case CatchRowEndOpens(busy: true))
        CatchLoadingIndicator.inline(color: t.ink2)
      else if (end is CatchRowEndOpens || endValue != null && onTap != null)
        Icon(CatchIcons.disclosure, size: CatchIconSize.xs, color: t.ink2),
    ];
    // A footer keeps the full width: the whole end sits above it.
    final onTitle = foot != null && edge.isNotEmpty;
    final pad = system
        ? switch (density) {
            CatchIndexRowSize.compact => CatchSpacing.micro10,
            CatchIndexRowSize.regular => CatchSpacing.s3,
            CatchIndexRowSize.roomy => CatchSpacing.micro14,
          }
        // A stacked row keeps a band above and below its copy; a
        // single-line row centres in the minimum height as before.
        : stacked
        ? CatchSpacing.s3
        : 0.0;
    final label =
        semanticLabel ??
        [
          title,
          ?badge?.label,
          if (hasSubtitle) subtitleText,
          if (hasBody) bodyText,
          if (hasMeta) metaText,
          if (endText.isNotEmpty) endText,
          ?endValue?.badge?.label,
          if (endDetail.isNotEmpty) endDetail,
        ].join(', ');
    final separateEnd = side != null && side != valueStack;
    // The row reads as one node; a chip or a control keeps its own beside it.
    final row = Row(
      crossAxisAlignment: hasBody || (onTimeline && lead != null)
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Expanded(
          child: CatchRowEndLayout(
            padding: pad,
            leadGap: system ? CatchSpacing.s3 : CatchSpacing.s4,
            endGap: CatchSpacing.s3,
            stackGap: CatchSpacing.s1,
            footerGap: CatchSpacing.micro6,
            centerLead: rankLead,
            alignEndToTop: hasBody && chip == null,
            singleLineWidth: side == null || stacked || badge != null
                ? null
                : catchIndexRowTitleWidth(context, title, titleStyle),
            endSlack: chip != null ? CatchButtonTokens.rowTargetSlack : 0,
            // Beside large text a wide end would break the title inside a
            // word, so it drops sooner, as it does in a field row.
            endShare: largeText ? 0.25 : 0.5,
            leading: lead == null || !separateEnd
                ? lead
                : ExcludeSemantics(child: lead),
            body: separateEnd
                ? Semantics(
                    button: onTap != null,
                    enabled: onTap != null,
                    selected: selected,
                    label: label,
                    onTap: onTap,
                    child: ExcludeSemantics(child: leadCopy),
                  )
                : leadCopy,
            trailing: onTitle
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: CatchSpacing.s2,
                    children: [
                      if (side != null) Flexible(child: side),
                      ...edge,
                    ],
                  )
                : side,
            footer: foot,
          ),
        ),
        if (edge.isNotEmpty && !onTitle) ...[
          if (side == null) gapW12 else gapW8,
          Padding(
            padding: EdgeInsets.symmetric(vertical: pad),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: CatchSpacing.s2,
              children: edge,
            ),
          ),
        ],
      ],
    );
    final surface = CatchRowPressSurface(
      onTap: onTap,
      semantics: separateEnd
          ? CatchRowPressSurfaceMode.none
          : CatchRowPressSurfaceMode.focus,
      // A system row's band follows its geometry; the legacy row keeps
      // its own rectangle above its own hairline.
      bandBuilder: system ? bandFor : null,
      selectedColor: system && selected ? t.tile : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: system ? null : Border(bottom: BorderSide(color: t.line)),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: system ? 0 : CatchLayout.eventTypeIndexRowHeight,
          ),
          child: row,
        ),
      ),
    );
    final result = separateEnd
        ? surface
        : Semantics(
            button: onTap != null,
            enabled: onTap != null,
            selected: selected,
            label: label,
            onTap: onTap,
            child: ExcludeSemantics(child: surface),
          );
    if (joinsNext != true) return result;
    // The marker's top within the row's padding, centred on the title line;
    // the next row, a step of the same kind, puts its marker at the same
    // height, so the line runs 3 px clear of both.
    final markerTop = (_titleLineHeight(context) - CatchSpacing.micro10) / 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        result,
        PositionedDirectional(
          start: time != null ? _lineInsetAfterTime : _lineInset,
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
  }

  /// The leading part the row draws itself: the date tile, the icon tile,
  /// the marker dot or the rank, in that order.
  Widget? _leadPart(BuildContext context, CatchTokens t) {
    final date = this.date;
    if (date != null) {
      final format = date.format;
      // The tile is at least [CatchSpacing.s16] tall; large text grows it.
      return ConstrainedBox(
        constraints: const BoxConstraints.tightFor(
          width: dateTileWidth,
        ).copyWith(minHeight: CatchSpacing.s16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: format?.accent ?? t.tile,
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
                  CatchText(date.day, variant: CatchTextVariant.labelBadge),
                  CatchText(
                    date.date,
                    variant: CatchTextVariant.displaySm,
                    numeric: true,
                  ),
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
              CatchIndexRowTone.neutral =>
                ground == CatchGround.tile || ground == CatchGround.nested
                    ? t.nested
                    : t.tile,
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
              CatchIndexRowTone.neutral => t.ink,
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

/// Marks its child as one step of a timeline, so the [CatchIndexRow] inside
/// lines its marker up with its title and, when [joinsNext], draws the 2 px
/// line from its marker down to the next step's. A timeline `CatchSection`
/// puts one on every row; the row places the line from its own time, density
/// and title size, so the line joins the markers even when a feature widget
/// wraps the row.
class CatchTimelineStepScope extends InheritedWidget {
  const CatchTimelineStepScope({
    super.key,
    required this.joinsNext,
    required super.child,
  });

  /// Whether a line runs on from this step to the next one.
  final bool joinsNext;

  /// Whether a line runs on from the nearest step, or null outside a
  /// timeline.
  static bool? joinsNextOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CatchTimelineStepScope>()
      ?.joinsNext;

  @override
  bool updateShouldNotify(CatchTimelineStepScope oldWidget) =>
      joinsNext != oldWidget.joinsNext;
}
