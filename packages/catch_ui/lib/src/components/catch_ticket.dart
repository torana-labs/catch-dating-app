import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_qr_image.dart';
import 'package:catch_ui/src/components/catch_ticket_divider.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// One fact on a guest ticket, such as When · Tue 3 Nov.
@immutable
class CatchTicketFact {
  const CatchTicketFact({required this.label, required this.value});

  final String label;
  final String value;
}

/// The guest's own ticket, as `@catch/web-ui` draws `CatchTicket`: the event
/// in its format colour, its facts, a perforation, then the code to show at
/// the door as a QR beside the guest and the code text.
///
/// Every string comes from the caller; the ticket owns only its drawing.
class CatchTicket extends StatelessWidget {
  const CatchTicket({
    super.key,
    required this.title,
    required this.format,
    required this.facts,
    this.organiser,
    this.formatLabel,
    this.code,
    this.codeValue,
    this.guest,
    this.codeHint,
    this.codeLabel,
    this.codeSize = CatchQrImageSize.md,
  }) : assert(
         (code == null && codeValue == null) || codeLabel != null,
         'A ticket with a code names it for screen readers.',
       );

  final String title;
  final CatchFormat format;
  final List<CatchTicketFact> facts;
  final String? organiser;
  final String? formatLabel;

  /// The code the guest can read out, when it is short enough to be read.
  final String? code;

  /// What the QR encodes for the door's scanner; the [code] itself when null.
  /// Without either, the ticket ends at its facts.
  final String? codeValue;
  final String? guest;

  /// The line under the code, such as Show this at the door.
  final String? codeHint;

  /// What a screen reader calls the QR code. A ticket with a code needs one.
  final String? codeLabel;

  /// Large where this is the ticket held up at the door: the code then stands
  /// over its text.
  final CatchQrImageSize codeSize;

  @override
  Widget build(BuildContext context) {
    final code = this.code;
    final qr = codeValue ?? code;
    final guest = this.guest;
    final codeHint = this.codeHint;
    final kicker = [?organiser, ?formatLabel].join(' · ');
    return Semantics(
      container: true,
      child: CatchSurface(
        padding: CatchSurfacePadding.none,
        // The format band keeps the tile's corners.
        child: ClipRRect(
          borderRadius: CatchSurface.tileCornersOf(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CatchSurface(
                block: CatchSurfaceBlock.band,
                color: _surfaceColor(format),
                padding: CatchSurfacePadding.md,
                child: CatchStack(
                  gap: CatchStackGap.g6,
                  children: [
                    if (kicker.isNotEmpty)
                      CatchText(
                        kicker,
                        variant: CatchTextVariant.labelKicker,
                        maxLines: 1,
                      ),
                    Semantics(
                      header: true,
                      child: CatchText(
                        title,
                        variant: CatchTextVariant.displaySection,
                      ),
                    ),
                  ],
                ),
              ),
              if (facts.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(CatchSpacing.s4),
                  child: CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g8,
                    equal: true,
                    children: [
                      for (final fact in facts)
                        CatchStack(
                          gap: CatchStackGap.g2,
                          children: [
                            CatchText(
                              fact.label,
                              variant: CatchTextVariant.labelBadge,
                              tone: CatchTextTone.secondary,
                              maxLines: 1,
                            ),
                            CatchText(
                              fact.value,
                              variant: CatchTextVariant.labelButton,
                              maxLines: 2,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              if (qr != null && qr.isNotEmpty) ...[
                const CatchTicketDivider(),
                Padding(
                  padding: const EdgeInsets.all(CatchSpacing.s4),
                  child: Flex(
                    direction: codeSize == CatchQrImageSize.lg
                        ? Axis.vertical
                        : Axis.horizontal,
                    mainAxisSize: MainAxisSize.min,
                    spacing: CatchSpacing.s4,
                    children: [
                      CatchQrImage(
                        value: qr,
                        semanticLabel: codeLabel!,
                        size: codeSize,
                      ),
                      Flexible(
                        fit: codeSize == CatchQrImageSize.lg
                            ? FlexFit.loose
                            : FlexFit.tight,
                        child: CatchStack(
                          gap: CatchStackGap.g2,
                          children: [
                            if (guest != null)
                              CatchText(
                                guest,
                                variant: CatchTextVariant.titleRow,
                                maxLines: 2,
                              ),
                            if (code != null)
                              CatchText(
                                code,
                                variant: CatchTextVariant.labelCode,
                                maxLines: 1,
                              ),
                            if (codeHint != null)
                              CatchText(
                                codeHint,
                                variant: CatchTextVariant.bodySmall,
                                tone: CatchTextTone.secondary,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

CatchSurfaceColor _surfaceColor(CatchFormat format) => switch (format) {
  CatchFormat.run => CatchSurfaceColor.run,
  CatchFormat.dinner => CatchSurfaceColor.dinner,
  CatchFormat.games => CatchSurfaceColor.games,
  CatchFormat.courts => CatchSurfaceColor.courts,
  CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
};
