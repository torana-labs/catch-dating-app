import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_dashed_outline_painter.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The system ChoiceCard layouts. tile: a card in a grid with a tick when
/// selected. day: a weekday over its date in a strip. add: dashed, to add one
/// more (a photo, a step).
enum CatchChoiceTileVariant { tile, day, add }

/// How a system card stands out at rest. [attention] draws the games yellow
/// ring (this one needs the host); [vacant] a dashed edge for an empty slot
/// that can be taken (a free room).
enum CatchChoiceTileEmphasis { regular, attention, vacant }

/// One of a few choices a person compares side by side: a kind of event with
/// its icon, a day in a strip, a room in a grid.
///
/// Answers to read one under the other are [CatchChoiceRow]s in one section.
/// A card each there would put boxes in a box.
///
/// The whole tile is one checked target, including its subtitle. The owning
/// ChoiceInput supplies group selection; a null action disables this item.
///
/// Its selection takes an ink outline, or the [format] colour when one is
/// given; a selected day fills with ink. An add card is a dashed button and has
/// no checked state. [emphasis] marks a card that needs the host or is vacant;
/// the selected outline and the focus ring still win.
///
/// [CatchChoiceRow]: CatchChoiceRow
class CatchChoiceTile extends StatefulWidget {
  const CatchChoiceTile({
    super.key,
    required this.title,
    required this.variant,
    this.contract,
    this.contractValue,
    this.contractExemption,
    this.subtitle,
    this.selected = false,
    this.onTap,
    this.format,
    this.icon,
    this.meta,
    this.trailing,
    this.emphasis = CatchChoiceTileEmphasis.regular,
  });

  final String title;
  final CatchContractFieldConstraints? contract;
  final String? contractValue;

  /// @public the field-contract lint reads it where the field is built.
  final String? contractExemption;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  final CatchChoiceTileVariant variant;

  /// Fills a selected card with this event colour instead of an ink outline.
  final CatchFormat? format;
  final IconData? icon;

  /// A small mark in a tile's corner, such as "4 of 4".
  final String? meta;

  /// A small mark, such as a CatchMarker for something booked: under a day's
  /// date, after [meta] in a tile's corner. It sizes to its content.
  final Widget? trailing;

  /// How the card stands out at rest.
  final CatchChoiceTileEmphasis emphasis;

  /// The smallest square an add card with a two-line title fits, at the
  /// reader's text size: a grid of photos picks its columns from it.
  static double addExtentOf(BuildContext context) {
    final style = CatchTextVariant.labelAction.style(
      CatchRootScope.sizeClassOf(context),
    );
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return CatchComponentLayout.choiceTileAddChrome + line.ceilToDouble() * 2;
  }

  @override
  State<CatchChoiceTile> createState() => _CatchChoiceTileState();
}

class _CatchChoiceTileState extends State<CatchChoiceTile> {
  bool _focused = false;

  @override
  void didUpdateWidget(CatchChoiceTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) _focused = false;
    if (_tapped && widget.selected != oldWidget.selected) {
      _tapped = false;
      catchSelectionHaptic();
    }
  }

  var _tapped = false;

  /// A tap ticks once it has changed the choice: one that picks or takes out
  /// this tile, and not one on the tile already picked or on an add card.
  VoidCallback? get _tap {
    final onTap = widget.onTap;
    if (onTap == null) return null;
    return () {
      _tapped = true;
      onTap();
      WidgetsBinding.instance.addPostFrameCallback((_) => _tapped = false);
    };
  }

  @override
  Widget build(BuildContext context) {
    final allowedContractValues = widget.contract?.enumValues;
    assert(
      widget.contract == null ||
          widget.contractValue == null ||
          allowedContractValues == null ||
          allowedContractValues.contains(widget.contractValue),
      'CatchChoiceTile value must be allowed by its contract.',
    );
    final t = CatchTokens.of(context);
    final variant = widget.variant;
    final ground = CatchRootScope.groundOf(context);
    final selected = widget.selected && variant != CatchChoiceTileVariant.add;
    final format = widget.format;
    final formatFill = selected && format != null;
    final dayFill = selected && variant == CatchChoiceTileVariant.day;
    final onTile = ground == CatchGround.tile || ground == CatchGround.nested;
    final Color? fill = formatFill
        ? format.accent
        : dayFill
        ? t.primary
        : onTile
        ? t.nested
        : ground.isNight
        ? t.tile
        : selected
        ? t.tile
        : null;
    final foreground = formatFill
        ? format.ink
        : dayFill
        ? t.onPrimary
        : variant == CatchChoiceTileVariant.add
        ? t.ink2
        : t.ink;
    final radius = BorderRadius.circular(
      variant == CatchChoiceTileVariant.day ? CatchRadius.sm : CatchRadius.md,
    );
    final BoxBorder? border = formatFill || dayFill
        ? null
        : _focused
        ? Border.all(color: t.focus, width: CatchStroke.focus)
        : selected
        ? Border.all(color: t.ink, width: CatchStroke.selected)
        : widget.emphasis == CatchChoiceTileEmphasis.attention
        ? Border.all(color: t.formatGames, width: CatchStroke.selected)
        : variant == CatchChoiceTileVariant.add ||
              widget.emphasis == CatchChoiceTileEmphasis.vacant ||
              onTile
        ? null
        : ground.isNight
        ? Border.all(color: t.line)
        : Border.all(color: t.controlLine, width: CatchStroke.control);
    final title = widget.title;
    final subtitle = widget.subtitle;
    final hasSubtitle = subtitle != null && subtitle.isNotEmpty;
    final meta = widget.meta;
    // A filled card (a picked day, a format fill) hands its mark the card's
    // own foreground as ink, so an ink marker stays visible on the fill.
    final theme = Theme.of(context);
    final trailing = widget.trailing == null || !(formatFill || dayFill)
        ? widget.trailing
        : Theme(
            data: theme.copyWith(
              extensions: [
                for (final extension in theme.extensions.values)
                  if (extension is! CatchTokens) extension,
                t.copyWith(ink: foreground),
              ],
            ),
            child: widget.trailing!,
          );
    final icon = widget.icon;
    final copy = Column(
      crossAxisAlignment: variant == CatchChoiceTileVariant.day
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: variant == CatchChoiceTileVariant.day ? 0 : CatchSpacing.micro2,
      children: variant == CatchChoiceTileVariant.day
          ? [
              // The rail sets a day tile's width, so a weekday or date too
              // wide at a large text scale shrinks to fit on one line
              // instead of breaking mid-word; at normal size nothing changes.
              // The line keeps its height, so a week's days stand level.
              IntrinsicHeight(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CatchText(
                    title,
                    variant: CatchTextVariant.labelBadge,
                    maxLines: 1,
                  ),
                ),
              ),
              if (hasSubtitle)
                IntrinsicHeight(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CatchText(
                      subtitle,
                      variant: CatchTextVariant.displayXs,
                      numeric: true,
                      maxLines: 1,
                    ),
                  ),
                ),
              ?trailing,
            ]
          : [
              CatchText(title, variant: CatchTextVariant.titleRow),
              if (hasSubtitle)
                Opacity(
                  opacity: _secondaryOpacity,
                  child: CatchText(
                    subtitle,
                    variant: CatchTextVariant.bodySmall,
                  ),
                ),
            ],
    );
    final metaText = meta == null
        ? null
        : Opacity(
            opacity: _secondaryOpacity,
            child: CatchText(meta, variant: CatchTextVariant.labelAction),
          );
    final Widget content = switch (variant) {
      CatchChoiceTileVariant.tile => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _tileMinHeight),
        child: Padding(
          padding: CatchInsets.tileContentCompact,
          child: Stack(
            // The check mark stands a little past the text's edge.
            clipBehavior: Clip.none,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: CatchSpacing.s2,
                children: [
                  if (icon != null) Icon(icon, size: CatchIconSize.control),
                  if (metaText != null || trailing != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: CatchSpacing.s1,
                        // Long meta wraps inside the card, as it does alone.
                        children: [
                          if (metaText != null) Flexible(child: metaText),
                          ?trailing,
                        ],
                      ),
                    ),
                  copy,
                ],
              ),
              if (selected)
                const PositionedDirectional(
                  end: -CatchSpacing.s1,
                  bottom: -CatchSpacing.s1,
                  child: _Tick(),
                ),
            ],
          ),
        ),
      ),
      // A minimum, not a fixed height: large text grows the day tile.
      CatchChoiceTileVariant.day => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CatchSpacing.s16),
        child: Padding(
          // Text that fills the height still keeps off the edge.
          padding: const EdgeInsets.all(CatchSpacing.micro6),
          child: Center(child: copy),
        ),
      ),
      CatchChoiceTileVariant.add => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _tileMinHeight),
        child: Padding(
          padding: CatchInsets.tileContentCompact,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: CatchSpacing.s1,
            children: [
              Icon(icon ?? CatchIcons.add, size: CatchIconSize.lg),
              CatchText(
                title,
                variant: CatchTextVariant.labelAction,
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    };
    Widget card = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        border: border,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: content,
        ),
      ),
    );
    final dashed =
        variant == CatchChoiceTileVariant.add ||
        (widget.emphasis == CatchChoiceTileEmphasis.vacant &&
            border == null &&
            !formatFill &&
            !dayFill);
    if (dashed) {
      card = CustomPaint(
        foregroundPainter: CatchDashedOutlinePainter(
          color: t.controlLine,
          radius: radius,
        ),
        child: card,
      );
    }
    final onTap = _tap;
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      checked: variant == CatchChoiceTileVariant.add ? null : widget.selected,
      inMutuallyExclusiveGroup: variant == CatchChoiceTileVariant.add
          ? null
          : true,
      enabled: onTap != null,
      label: [title, if (hasSubtitle) subtitle, ?meta].join('\n'),
      onTap: onTap,
      child: Opacity(
        // Fading means "you cannot have this". What is chosen is what holds,
        // also when it cannot change, so it never fades.
        opacity: onTap == null && !selected ? CatchOpacity.disabledControl : 1,
        // Hears the card's focus for its ring. The press surface inside takes
        // the focus, so one Tab reaches the card and Enter picks it.
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (focused) {
            if (_focused != focused) setState(() => _focused = focused);
          },
          child: ClipRRect(
            borderRadius: radius,
            child: CatchRowPressSurface(
              onTap: onTap,
              semantics: CatchRowPressSurfaceMode.focus,
              child: card,
            ),
          ),
        ),
      ),
    );
  }

  /// Subtitles, day names and meta at 78% of the card's ink.
  static const double _secondaryOpacity = 0.78;

  static const double _tileMinHeight = CatchComponentLayout.choiceTileMinHeight;
}

/// The ink tick in a selected tile's corner.
class _Tick extends StatelessWidget {
  const _Tick();

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: CatchIconSize.row,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: CatchTokens.editorialBlack,
      ),
      child: Icon(
        CatchIcons.check,
        size: CatchIconSize.xs,
        color: CatchTokens.editorialWhite,
      ),
    ),
  );
}
