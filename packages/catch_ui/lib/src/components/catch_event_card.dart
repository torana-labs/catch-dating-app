import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar_row.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_metric_tile.dart';
import 'package:catch_ui/src/components/catch_metric_value.dart';
import 'package:catch_ui/src/components/catch_person_avatar_item.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_marker.dart';
import 'package:catch_ui/src/primitives/catch_network_image.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The system EventCard variants.
///
/// [poster]: the one event a screen is about, in its format colour with a big
/// title and counts. [cover]: photo-led, for feeds and grids. [compact]: a
/// smaller square cover for rails and dense grids. [external]: an event hosted
/// elsewhere, as a tile that links out and never opens an event page.
enum CatchEventCardVariant { poster, cover, compact, external }

/// Where the event stands. Cancelled and past events read quieter.
enum CatchEventCardStatus { onSale, soldOut, cancelled, live, past }

/// One event as a card, in the system's EventCard API.
///
/// The poster is a spotlight in the [format] colour with the [when] badge and
/// the [formatLabel] kicker on top, the title and the [place], then the
/// [counts] (one to three values in equal boxes across the card) and, on a
/// line of their own, the [people] who are coming, with a "+N" for the rest of
/// [peopleTotal]. The spotlight sets the
/// format for everything inside it, so the text takes the format ink.
///
/// Cover and compact lead with the [imageUrl] photo, with the [when] and
/// [flag] badges over it, then the title, [place], [price] and faces under
/// it. Without a photo the title sits on the format colour instead. Compact
/// is a square; cover is four by three. Both take the width their parent
/// gives them.
///
/// External is a tile: the format dot and [formatLabel], the [source] it is
/// hosted on, the title, [when] and [place], and the [linkLabel] that says it
/// opens elsewhere.
///
/// Callers format every value and word every label; the card owns the layout
/// and the tint, both from tokens.
class CatchEventCard extends StatelessWidget {
  const CatchEventCard({
    super.key,
    required this.title,
    required this.format,
    this.variant = CatchEventCardVariant.poster,
    this.formatLabel,
    this.when,
    this.place,
    this.flag,
    this.counts = const <CatchMetricValue>[],
    this.people = const <CatchPersonAvatarItem>[],
    this.peopleTotal,
    this.price,
    this.imageUrl,
    this.source,
    this.linkLabel,
    this.status,
    this.onTap,
    this.semanticLabel,
  });

  final String title;

  /// Tints the poster, the cover without a photo and the external dot.
  final CatchFormat format;
  final CatchEventCardVariant variant;

  /// The format's name as a kicker: "Trivia".
  final String? formatLabel;

  /// The badge: "Tonight · doors at 7:30" on posters, "Sat 8:00 PM" on covers.
  final String? when;
  final String? place;

  /// Cover and compact: the solid badge at the top right, "Sold out".
  final String? flag;

  /// Poster: one to three values with their labels, 26 Booked, 4 Waitlist.
  final List<CatchMetricValue> counts;

  /// The first faces of who is coming: up to four on the poster, three on
  /// cover and compact.
  final List<CatchPersonAvatarItem> people;

  /// Everyone coming, for the "+N" after [people]; null counts [people].
  final int? peopleTotal;

  /// Cover and compact: the price line, "₹600" or "Free".
  final String? price;

  /// Cover and compact: the photo. Null or empty shows the title on the
  /// format colour; a photo that fails to load shows the colour alone.
  final String? imageUrl;

  /// External: where it is hosted, as the caller words it, "On Townhall".
  final String? source;

  /// External: the link's words, "Tickets".
  final String? linkLabel;

  /// Cancelled and past events quieten the cover and compact text.
  final CatchEventCardStatus? status;
  final VoidCallback? onTap;

  /// The button's label when [onTap] is set; null reads the card's text.
  final String? semanticLabel;

  /// At large text nothing is cut: lines wrap and the card grows.
  static bool _largeText(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >= 1.4;

  /// The most faces the poster shows before the "+N".
  static const int peopleLimit = 4;

  /// The most faces cover and compact show before the "+N".
  static const int coverPeopleLimit = 3;

  @override
  Widget build(BuildContext context) {
    switch (variant) {
      case CatchEventCardVariant.poster:
        final when = this.when;
        final formatLabel = this.formatLabel;
        final place = this.place;
        final counts = this.counts;
        final people = this.people;
        final largeText = _largeText(context);
        return CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: _surfaceColor(format),
          onPress: onTap,
          semanticLabel: semanticLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.s4,
            children: [
              if (when != null || formatLabel != null)
                // A Wrap, not a Row: the badge and kicker keep their own
                // widths side by side, and a kicker too long to fit drops
                // to its own line, ellipsised at the card's width.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: CatchSpacing.s3,
                  runSpacing: CatchSpacing.s2,
                  children: [
                    if (when != null)
                      CatchBadge(
                        label: when,
                        emphasis: CatchBadgeEmphasis.solid,
                      ),
                    if (formatLabel != null)
                      CatchText(
                        formatLabel,
                        variant: CatchTextVariant.labelKicker,
                        maxLines: 1,
                      ),
                  ],
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CatchSpacing.micro6,
                children: [
                  Semantics(
                    header: true,
                    child: CatchText(
                      title,
                      variant: CatchTextVariant.displayTitle,
                    ),
                  ),
                  if (place != null)
                    CatchText(place, variant: CatchTextVariant.body),
                ],
              ),
              // Numbers sit beside numbers: equal columns across the card, or
              // one under the other at large text. Faces get their own line.
              if (counts.isNotEmpty)
                IntrinsicHeight(
                  child: Flex(
                    direction: largeText ? Axis.vertical : Axis.horizontal,
                    spacing: CatchSpacing.s2,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final count in counts)
                        Flexible(
                          flex: largeText ? 0 : 1,
                          fit: largeText ? FlexFit.loose : FlexFit.tight,
                          child: CatchMetricTile.stat(
                            label: count.label,
                            value: count.unit.isEmpty
                                ? count.value
                                : '${count.value} ${count.unit}',
                            mode: CatchMetricTileMode.tinted,
                          ),
                        ),
                    ],
                  ),
                ),
              if (people.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CatchAvatarRow(
                    items: people,
                    totalCount: peopleTotal,
                    size: GeneratedCatchSizeTokens.avatarSm,
                    limit: CatchEventCard.peopleLimit,
                    borderColor: format.accent,
                    countLabelBuilder: _plus,
                  ),
                ),
            ],
          ),
        );

      case CatchEventCardVariant.cover || CatchEventCardVariant.compact:
        final compact = variant == CatchEventCardVariant.compact;
        final largeText = _largeText(context);
        final aspect = compact ? 1.0 : 4 / 3;
        final url = imageUrl?.trim() ?? '';
        final photo = url.isNotEmpty;
        final quiet =
            status == CatchEventCardStatus.cancelled ||
            status == CatchEventCardStatus.past;
        final when = this.when;
        final flag = this.flag;
        final formatLabel = this.formatLabel;
        final place = this.place;
        final price = this.price;
        final people = this.people;

        final badges = when == null && flag == null
            ? null
            : Row(
                mainAxisAlignment: when == null
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CatchSpacing.s2,
                children: [
                  if (when != null) Flexible(child: CatchBadge(label: when)),
                  if (flag != null)
                    CatchBadge(label: flag, emphasis: CatchBadgeEmphasis.solid),
                ],
              );
        final media = Stack(
          children: [
            if (photo)
              CatchNetworkImage(
                url,
                aspect: aspect,
                corner: CatchNetworkImageSize.xl,
                placeholder: _imageColor(format),
              )
            else
              CatchSurface(
                block: CatchSurfaceBlock.spotlight,
                color: _surfaceColor(format),
                aspect: aspect,
                padding: compact
                    ? CatchSurfacePadding.md
                    : CatchSurfacePadding.lg,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: CatchSpacing.s1,
                  children: [
                    // Room as tall as a badge, so a long title grows the card
                    // and never reaches under the badges.
                    if (badges != null)
                      const Visibility(
                        visible: false,
                        maintainState: true,
                        maintainAnimation: true,
                        maintainSize: true,
                        child: CatchBadge(label: '\u200B'),
                      ),
                    if (formatLabel != null)
                      CatchText(
                        formatLabel,
                        variant: CatchTextVariant.labelKicker,
                        maxLines: 1,
                      ),
                    Semantics(
                      header: true,
                      child: CatchText(
                        title,
                        variant: compact
                            ? CatchTextVariant.displayXs
                            : CatchTextVariant.displaySection,
                        maxLines: largeText ? null : 3,
                      ),
                    ),
                  ],
                ),
              ),
            if (badges != null)
              PositionedDirectional(
                start: CatchSpacing.s3,
                end: CatchSpacing.s3,
                top: CatchSpacing.s3,
                child: badges,
              ),
          ],
        );

        final textTone = quiet ? CatchTextTone.tertiary : CatchTextTone.inherit;
        final meta = Padding(
          padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.micro2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.micro3,
            children: [
              if (photo)
                Semantics(
                  header: true,
                  child: CatchText(
                    title,
                    variant: CatchTextVariant.titleBar,
                    tone: textTone,
                    maxLines: largeText ? null : 2,
                  ),
                ),
              if (place != null)
                CatchText(
                  place,
                  variant: CatchTextVariant.bodySmall,
                  tone: quiet
                      ? CatchTextTone.tertiary
                      : CatchTextTone.secondary,
                  // Who, where and how far rarely fit on one line.
                  maxLines: largeText ? null : 2,
                ),
              if (price != null || people.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: CatchSpacing.s1),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    spacing: CatchSpacing.s2,
                    children: [
                      if (price != null)
                        Flexible(
                          child: CatchText(
                            price,
                            variant: CatchTextVariant.labelAction,
                            tone: textTone,
                            maxLines: 1,
                          ),
                        ),
                      if (people.isNotEmpty)
                        CatchAvatarRow(
                          items: people,
                          totalCount: peopleTotal,
                          size: GeneratedCatchSizeTokens.avatarXs,
                          limit: CatchEventCard.coverPeopleLimit,
                          countLabelBuilder: _plus,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );

        final body = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: CatchSpacing.micro10,
          children: [media, meta],
        );
        final onTap = this.onTap;
        if (onTap == null) return body;
        return CatchSurface(
          block: CatchSurfaceBlock.plain,
          onPress: onTap,
          semanticLabel: semanticLabel,
          child: body,
        );

      case CatchEventCardVariant.external:
        final formatLabel = this.formatLabel;
        final source = this.source;
        final linkLabel = this.linkLabel;
        final line = switch ((when, place)) {
          (final String time, final String venue) => '$time · $venue',
          (final String time, null) => time,
          (null, final String venue) => venue,
          (null, null) => null,
        };
        return CatchSurface(
          onPress: onTap,
          semanticLabel: semanticLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CatchSpacing.s2,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: CatchSpacing.s3,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: CatchSpacing.micro6,
                      children: [
                        CatchMarker(
                          size: CatchMarkerSize.sm,
                          tone: CatchMarkerTone.format,
                          format: format,
                        ),
                        if (formatLabel != null)
                          Flexible(
                            child: CatchText(
                              formatLabel,
                              variant: CatchTextVariant.labelBadge,
                              maxLines: 1,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (source != null)
                    Flexible(
                      child: CatchText(
                        source,
                        variant: CatchTextVariant.labelKicker,
                        tone: CatchTextTone.secondary,
                        maxLines: 1,
                      ),
                    ),
                ],
              ),
              Semantics(
                header: true,
                child: CatchText(
                  title,
                  variant: CatchTextVariant.titleBar,
                  maxLines: 2,
                ),
              ),
              if (line != null)
                CatchText(
                  line,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              if (linkLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: CatchSpacing.s1),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: CatchSpacing.s1,
                    children: [
                      Flexible(
                        child: CatchText(
                          linkLabel,
                          variant: CatchTextVariant.labelAction,
                          maxLines: 1,
                        ),
                      ),
                      CatchIcon(
                        CatchIcons.openExternal,
                        size: CatchIconSize.xs,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
    }
  }
}

String _plus(int count) => '+$count';

CatchSurfaceColor _surfaceColor(CatchFormat format) => switch (format) {
  CatchFormat.run => CatchSurfaceColor.run,
  CatchFormat.dinner => CatchSurfaceColor.dinner,
  CatchFormat.games => CatchSurfaceColor.games,
  CatchFormat.courts => CatchSurfaceColor.courts,
  CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
};

CatchNetworkImageColor _imageColor(CatchFormat format) => switch (format) {
  CatchFormat.run => CatchNetworkImageColor.run,
  CatchFormat.dinner => CatchNetworkImageColor.dinner,
  CatchFormat.games => CatchNetworkImageColor.games,
  CatchFormat.courts => CatchNetworkImageColor.courts,
  CatchFormat.nightsOut => CatchNetworkImageColor.nightsOut,
};
