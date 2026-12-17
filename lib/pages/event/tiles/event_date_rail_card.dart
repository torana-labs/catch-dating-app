import 'dart:math' as math;

import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/events/parts/event_activity_visuals.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/pages/event/tiles/event_rail_data.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

const double _dateRailWidth = CatchLayout.eventDateRailWidth;
const double _ticketNotchRadius = CatchLayout.ticketNotchRadius;
const double _ticketNotchDepth = CatchLayout.ticketNotchDepth;

enum EventDateRailCardStripPosition { single, first, middle, last }

EventDateRailCardStripPosition eventDateRailCardStripPositionFor(
  int index,
  int total,
) {
  if (total <= 1) return EventDateRailCardStripPosition.single;
  if (index == 0) return EventDateRailCardStripPosition.first;
  if (index == total - 1) return EventDateRailCardStripPosition.last;
  return EventDateRailCardStripPosition.middle;
}

class EventDateRailCard extends StatelessWidget {
  /// A ticket for a full event: discovery and organizer surfaces.
  EventDateRailCard({
    super.key,
    required Event event,
    required this.kicker,
    this.title,
    this.supportingLabel,
    this.priceLabel,
    this.capacityLabel,
    this.statusLabel,
    this.showAttendeeSignal = false,
    this.stripPosition = EventDateRailCardStripPosition.single,
    this.heroTag,
    this.onTap,
  }) : data = EventRailData.fromEvent(event);

  /// A ticket for one of the guest's own events, from its event card. It
  /// shows capacity terms, never live counts.
  EventDateRailCard.card({
    super.key,
    required GuestEventCard card,
    required this.kicker,
    this.title,
    this.supportingLabel,
    this.priceLabel,
    this.capacityLabel,
    this.statusLabel,
    this.stripPosition = EventDateRailCardStripPosition.single,
    this.heroTag,
    this.onTap,
  }) : data = EventRailData.fromCard(card),
       showAttendeeSignal = false;

  const EventDateRailCard.data({
    super.key,
    required this.data,
    required this.kicker,
    this.title,
    this.supportingLabel,
    this.priceLabel,
    this.capacityLabel,
    this.statusLabel,
    this.showAttendeeSignal = false,
    this.stripPosition = EventDateRailCardStripPosition.single,
    this.heroTag,
    this.onTap,
  });

  final EventRailData data;
  final String kicker;
  final String? title;
  final String? supportingLabel;
  final String? priceLabel;
  final String? capacityLabel;
  final String? statusLabel;
  final bool showAttendeeSignal;
  final EventDateRailCardStripPosition stripPosition;
  final Object? heroTag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final visual = eventActivityVisual(data.activityKind, context: context);
    final effectiveStatus = statusLabel?.trim();
    final effectiveSupporting = supportingLabel?.trim();
    final effectiveTitle = title?.trim().isNotEmpty == true
        ? title!.trim()
        : data.identityTitle;
    final effectivePrice = (priceLabel ?? data.priceLabelFor(context.l10n))
        .trim();
    final effectiveCapacity = capacityLabel?.trim() ?? data.capacityLabel;
    final decisionLabel = [
      EventFormatters.time(data.startTime),
      effectiveCapacity,
    ].where((label) => label.trim().isNotEmpty).join(' · ');
    final showDecisionStatus =
        effectiveStatus != null &&
        effectiveStatus.isNotEmpty &&
        !decisionLabel.toLowerCase().contains(effectiveStatus.toLowerCase());
    final perforationTop =
        stripPosition == EventDateRailCardStripPosition.single ||
            stripPosition == EventDateRailCardStripPosition.first
        ? CatchSpacing.s4
        : 0.0;
    final perforationBottom =
        stripPosition == EventDateRailCardStripPosition.single ||
            stripPosition == EventDateRailCardStripPosition.last
        ? CatchSpacing.s4
        : 0.0;
    final physicalElevation =
        stripPosition == EventDateRailCardStripPosition.single
        ? CatchElevation.physicalTicket
        : 0.0;
    final semanticLabel = <String>[
      effectiveTitle,
      kicker,
      data.longDateLabel,
      if (effectiveSupporting != null && effectiveSupporting.isNotEmpty)
        effectiveSupporting,
      decisionLabel,
      if (showDecisionStatus) effectiveStatus,
      effectivePrice,
    ].whereType<String>().where((label) => label.isNotEmpty).join(', ');
    final ticket = PhysicalShape(
      clipper: _DateRailTicketClipper(position: stripPosition),
      clipBehavior: Clip.antiAlias,
      color: t.surface,
      shadowColor: CatchElevation.physicalShadow,
      child: CatchSurface(
        block: CatchSurfaceBlock.plain,
        padding: CatchSurfacePadding.none,
        onPress: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: _dateRailWidth),
              child: Padding(
                padding: CatchInsets.eventTicketBody,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CatchMetadataText(
                      kicker,
                      color: visual.accent,
                      uppercase: true,
                    ),
                    gapH6,
                    CatchText(
                      effectiveTitle,
                      variant: CatchTextVariant.displaySm,
                      maxLines: 1,
                    ),
                    if (effectiveSupporting != null &&
                        effectiveSupporting.isNotEmpty) ...[
                      gapH4,
                      CatchText(
                        effectiveSupporting,
                        maxLines: 2,
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
                    ],
                    if (showAttendeeSignal && data.signedUpCount > 0) ...[
                      gapH8,
                      CatchAvatarRow(
                        countLabelBuilder: catchAvatarCountLabelBuilder(
                          context.l10n,
                        ),
                        items: const [],
                        totalCount: data.signedUpCount,
                        size: 24,
                        veiledCount: data.signedUpCount,
                        veiledColors: ActivityPalette.resolve(
                          context,
                          data.activityKind,
                        ).avatarColors,
                      ),
                    ],
                    gapH8,
                    EventTicketStubRow(
                      decisionLabel: decisionLabel,
                      statusLabel: effectiveStatus,
                      priceLabel: effectivePrice,
                      statusColor: visual.accent,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: _dateRailWidth,
              child: DateRail(
                startTime: data.startTime,
                format: catchFormatForActivity(data.activityKind),
                activityIcon: visual.icon,
              ),
            ),
            Positioned(
              left: _dateRailWidth,
              top: perforationTop,
              bottom: perforationBottom,
              child: IgnorePointer(
                child: PerforationDivider(color: t.ticketPerforationLine),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                child: CustomPaint(
                  painter: _DateRailTicketBorderPainter(
                    color: t.line2,
                    position: stripPosition,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final card = physicalElevation == 0
        ? ticket
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        : CustomPaint(
            painter: _DateRailTicketShadowPainter(
              color: CatchElevation.physicalShadow,
              elevation: physicalElevation,
              position: stripPosition,
            ),
            child: ticket,
          );
    final cardWithHero = heroTag == null
        ? card
        : CatchHeroViewport(tag: heroTag!, child: card);
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      hint: onTap == null
          ? null
          : context.l10n.eventsEventDateRailCardSemanticsOpensEventDetails,
      onTap: onTap,
      child: ExcludeSemantics(child: cardWithHero),
    );
  }
}

/// Canonical decision row used by date-rail and agenda ticket compositions.
class EventTicketStubRow extends StatelessWidget {
  const EventTicketStubRow({
    super.key,
    required this.decisionLabel,
    required this.priceLabel,
    required this.statusColor,
    this.statusLabel,
  });

  final String decisionLabel;
  final String? statusLabel;
  final String priceLabel;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final effectiveStatus = statusLabel?.trim();
    final showStatus =
        effectiveStatus != null &&
        effectiveStatus.isNotEmpty &&
        !decisionLabel.toLowerCase().contains(effectiveStatus.toLowerCase());
    final decisionSpan = TextSpan(
      style: CatchTextStyles.monoLabelS(context, color: t.ink2),
      children: [
        TextSpan(text: decisionLabel.toUpperCase()),
        if (showStatus)
          TextSpan(
            text: ' · ${effectiveStatus.toUpperCase()}',
            style: CatchTextStyles.monoLabelS(context, color: statusColor),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final shouldStack =
            textScaler.scale(1) > 1.3 ||
            constraints.maxWidth <
                CatchLayout.eventTicketDecisionInlineMinWidth;
        Text decisionText({required int maxLines}) => Text.rich(
          decisionSpan,
          key: const ValueKey('event_date_rail_card.decision'),
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
        );
        final priceText = Text(
          priceLabel.toUpperCase(),
          key: const ValueKey('event_date_rail_card.price'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: CatchTextStyles.monoCapsLabel(context, color: t.ink),
        );
        if (shouldStack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              decisionText(maxLines: 2),
              gapH4,
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: priceText,
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: decisionText(maxLines: 1)),
            gapW12,
            priceText,
          ],
        );
      },
    );
  }
}

Path _dateRailTicketPath(
  Size size, {
  required EventDateRailCardStripPosition position,
}) {
  final shapeTop =
      position == EventDateRailCardStripPosition.single ||
      position == EventDateRailCardStripPosition.first;
  final shapeBottom =
      position == EventDateRailCardStripPosition.single ||
      position == EventDateRailCardStripPosition.last;
  final radius = math.min(CatchRadius.md, size.shortestSide / 2);
  final notchCenterX = math.min(
    math.max(_dateRailWidth, radius + _ticketNotchRadius),
    size.width - radius - _ticketNotchRadius,
  );
  const circleKappa = 0.5522847498;
  final notchLeft = notchCenterX - _ticketNotchRadius;
  final notchRight = notchCenterX + _ticketNotchRadius;
  final bottom = size.height;

  final path = Path();
  path.moveTo(shapeTop ? radius : 0, 0);
  if (shapeTop) {
    path
      ..lineTo(notchLeft, 0)
      ..cubicTo(
        notchLeft,
        circleKappa * _ticketNotchDepth,
        notchCenterX - circleKappa * _ticketNotchRadius,
        _ticketNotchDepth,
        notchCenterX,
        _ticketNotchDepth,
      )
      ..cubicTo(
        notchCenterX + circleKappa * _ticketNotchRadius,
        _ticketNotchDepth,
        notchRight,
        circleKappa * _ticketNotchDepth,
        notchRight,
        0,
      )
      ..lineTo(size.width - radius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, radius);
  } else {
    path.lineTo(size.width, 0);
  }

  path.lineTo(size.width, bottom - (shapeBottom ? radius : 0));
  if (shapeBottom) {
    path.quadraticBezierTo(size.width, bottom, size.width - radius, bottom);
  }

  if (shapeBottom) {
    path
      ..lineTo(notchRight, bottom)
      ..cubicTo(
        notchRight,
        bottom - circleKappa * _ticketNotchDepth,
        notchCenterX + circleKappa * _ticketNotchRadius,
        bottom - _ticketNotchDepth,
        notchCenterX,
        bottom - _ticketNotchDepth,
      )
      ..cubicTo(
        notchCenterX - circleKappa * _ticketNotchRadius,
        bottom - _ticketNotchDepth,
        notchLeft,
        bottom - circleKappa * _ticketNotchDepth,
        notchLeft,
        bottom,
      )
      ..lineTo(radius, bottom)
      ..quadraticBezierTo(0, bottom, 0, bottom - radius);
  } else {
    path
      ..lineTo(0, bottom)
      ..lineTo(0, bottom);
  }

  path.lineTo(0, shapeTop ? radius : 0);
  if (shapeTop) {
    path.quadraticBezierTo(0, 0, radius, 0);
  }
  return path..close();
}

// ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
class _DateRailTicketClipper extends CustomClipper<Path> {
  const _DateRailTicketClipper({required this.position});

  final EventDateRailCardStripPosition position;

  @override
  Path getClip(Size size) => _dateRailTicketPath(size, position: position);

  @override
  bool shouldReclip(covariant _DateRailTicketClipper oldClipper) {
    return oldClipper.position != position;
  }
}

// ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
class _DateRailTicketShadowPainter extends CustomPainter {
  const _DateRailTicketShadowPainter({
    required this.color,
    required this.elevation,
    required this.position,
  });

  final Color color;
  final double elevation;
  final EventDateRailCardStripPosition position;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || elevation <= 0) return;
    canvas.drawShadow(
      _dateRailTicketPath(size, position: position),
      color,
      elevation,
      false,
    );
  }

  @override
  bool shouldRepaint(covariant _DateRailTicketShadowPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.elevation != elevation ||
        oldDelegate.position != position;
  }
}

// ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
class _DateRailTicketBorderPainter extends CustomPainter {
  const _DateRailTicketBorderPainter({
    required this.color,
    required this.position,
  });

  final Color color;
  final EventDateRailCardStripPosition position;

  @override
  void paint(Canvas canvas, Size size) {
    final excludeBottomEdge =
        position == EventDateRailCardStripPosition.first ||
        position == EventDateRailCardStripPosition.middle;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = CatchStroke.hairline;
    if (excludeBottomEdge) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, size.width, size.height - 1));
    }
    canvas.drawPath(_dateRailTicketPath(size, position: position), paint);
    if (excludeBottomEdge) canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DateRailTicketBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.position != position;
  }
}

class PerforationDivider extends StatelessWidget {
  const PerforationDivider({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: CatchStroke.hairline,
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      child: CustomPaint(painter: _PerforationPainter(color: color)),
    );
  }
}

// ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
class _PerforationPainter extends CustomPainter {
  const _PerforationPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = CatchStroke.underline
      ..strokeCap = StrokeCap.round;
    var y = CatchLayout.ticketPerforationStartOffset;
    while (y < size.height) {
      canvas.drawLine(
        Offset(0, y),
        Offset(0, y + CatchLayout.ticketPerforationDashLength),
        paint,
      );
      y += CatchLayout.ticketPerforationStride;
    }
  }

  @override
  bool shouldRepaint(covariant _PerforationPainter oldDelegate) =>
      oldDelegate.color != color;
}

class DateRail extends StatelessWidget {
  const DateRail({
    super.key,
    required this.startTime,
    required this.format,
    required this.activityIcon,
  });

  final DateTime startTime;

  /// The event's format: the rail is a band in its colour.
  final CatchFormat format;
  final IconData activityIcon;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final onColor = format.ink;
    final mutedOnColor = t.onFillMuted(format.accent);
    return SizedBox(
      width: _dateRailWidth,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CatchSurface(
            block: CatchSurfaceBlock.band,
            color: _bandColor(format),
            padding: CatchSurfacePadding.none,
            child: const SizedBox.shrink(),
          ),
          Positioned(
            left: -CatchSpacing.s2,
            bottom: -CatchSpacing.micro10,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Icon(
                  activityIcon,
                  key: const ValueKey('event_date_rail_card.activity_glyph'),
                  size: CatchLayout.eventDateRailGlyphSize,
                  color: onColor.withValues(
                    alpha: CatchOpacity.eventDateRailGlyph,
                  ),
                ),
              ),
            ),
          ),
          // A format band's content is always on the day theme: every
          // format's ink is the day ink.
          Theme(
            data: CatchTheme.light,
            child: Padding(
              padding: CatchInsets.tileVertical,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    EventFormatters.shortWeekday(startTime).toUpperCase(),
                    style: CatchTextStyles.monoLabelS(
                      context,
                      color: mutedOnColor,
                    ),
                  ),
                  gapH4,
                  CatchText(
                    context.l10n.eventsEventDateRailCardTextDay(
                      day: startTime.day,
                    ),
                    variant: CatchTextVariant.displaySection,
                    tone: CatchTextTone.primary,
                  ),
                  gapH3,
                  Text(
                    EventFormatters.shortMonth(startTime).toUpperCase(),
                    style: CatchTextStyles.monoLabelS(
                      context,
                      color: mutedOnColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

CatchSurfaceColor _bandColor(CatchFormat format) => switch (format) {
  CatchFormat.run => CatchSurfaceColor.run,
  CatchFormat.dinner => CatchSurfaceColor.dinner,
  CatchFormat.games => CatchSurfaceColor.games,
  CatchFormat.courts => CatchSurfaceColor.courts,
  CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
};
