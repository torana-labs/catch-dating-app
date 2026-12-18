import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_ticket_divider.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// One fact on a guest ticket, such as When · Tue 3 Nov.
@immutable
class CatchGuestTicketFact {
  const CatchGuestTicketFact({required this.label, required this.value});

  final String label;
  final String value;
}

/// Whether the ticket still admits its guest.
enum CatchGuestTicketStatus { valid, used, refunded }

/// The guest's own ticket, as `@catch/web-ui` draws `CatchTicket`: the event
/// in its format colour, its facts, a perforation, then the code to show at
/// the door as a QR beside the guest and the code text. A used or refunded
/// ticket fades its code and carries a badge.
///
/// Every string comes from the caller; the ticket owns only its drawing.
class CatchGuestTicket extends StatelessWidget {
  const CatchGuestTicket({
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
    this.status = CatchGuestTicketStatus.valid,
    this.statusLabel,
  });

  final String title;
  final CatchFormat format;
  final List<CatchGuestTicketFact> facts;
  final String? organiser;
  final String? formatLabel;

  /// The code the guest reads out. Without one the ticket ends at its facts.
  final String? code;

  /// What the QR encodes for the door's scanner; the [code] itself when null.
  final String? codeValue;
  final String? guest;

  /// The line under the code, such as Show this at the door.
  final String? codeHint;

  /// What a screen reader calls the QR code.
  final String? codeLabel;
  final CatchGuestTicketStatus status;

  /// The badge for a used or refunded ticket.
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    final code = this.code;
    final guest = this.guest;
    final codeHint = this.codeHint;
    final statusLabel = this.statusLabel;
    final kicker = [?organiser, ?formatLabel].join(' · ');
    final valid = status == CatchGuestTicketStatus.valid;
    return Semantics(
      container: true,
      child: CatchSurface(
        padding: CatchSurfacePadding.none,
        // The format band keeps the tile's corners.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(CatchRadius.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CatchSurface(
                block: CatchSurfaceBlock.band,
                color: _surfaceColor(format),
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
              if (code != null && code.isNotEmpty) ...[
                const CatchTicketDivider(),
                Padding(
                  padding: const EdgeInsets.all(CatchSpacing.s4),
                  child: Row(
                    spacing: CatchSpacing.s4,
                    children: [
                      Opacity(
                        opacity: valid ? 1 : CatchOpacity.guestTicketSpentCode,
                        child: QrImageView(
                          data: codeValue ?? code,
                          semanticsLabel: codeLabel ?? '',
                          size: CatchLayout.guestTicketQrExtent,
                          // Ink on white on every ground, as the web draws
                          // it: some door scanners misread an inverted code.
                          padding: const EdgeInsets.all(CatchSpacing.s2),
                          backgroundColor: CatchTokens.editorialWhite,
                          eyeStyle: QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: CatchTokens.light.ink,
                          ),
                          dataModuleStyle: QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: CatchTokens.light.ink,
                          ),
                        ),
                      ),
                      Expanded(
                        child: CatchStack(
                          gap: CatchStackGap.g2,
                          children: [
                            if (guest != null)
                              CatchText(
                                guest,
                                variant: CatchTextVariant.titleRow,
                                maxLines: 2,
                              ),
                            CatchText(
                              code,
                              variant: CatchTextVariant.labelCode,
                              tone: valid
                                  ? CatchTextTone.primary
                                  : CatchTextTone.secondary,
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
              if (!valid && statusLabel != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CatchSpacing.s4,
                    0,
                    CatchSpacing.s4,
                    CatchSpacing.s4,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: CatchBadge(
                      label: statusLabel,
                      tone: status == CatchGuestTicketStatus.used
                          ? CatchBadgeTone.neutral
                          : CatchBadgeTone.danger,
                    ),
                  ),
                ),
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
