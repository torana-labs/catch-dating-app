import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What a booking dock shows: its action and the lines around it. A screen
/// puts it in the [CatchDock] of its dock slot.
@immutable
class EventDockContent {
  const EventDockContent({
    required this.primary,
    this.summary,
    this.header,
    this.footer,
  });

  final CatchDockAction primary;
  final Widget? summary;
  final Widget? header;
  final Widget? footer;
}

class EventBookingDock extends StatelessWidget {
  const EventBookingDock({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingContent,
    this.buttonKey,
    this.isLoading = false,
    this.buttonAccentColor,
    this.catchLine,
    this.catchLineAccent,
    this.footnote,
    this.errorMessage,
    this.upsell,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? leadingContent;
  final Key? buttonKey;
  final bool isLoading;
  final Color? buttonAccentColor;
  final String? catchLine;
  final Color? catchLineAccent;
  final String? footnote;
  final String? errorMessage;

  /// Paid membership offer shown above the dock when it would help.
  final Widget? upsell;

  /// What this dock shows, for a screen's dock slot.
  EventDockContent get content {
    final error = errorMessage;
    final catchLine = this.catchLine;
    final footnote = this.footnote;
    final header = [
      ?upsell,
      if (error != null) CatchBanner.error(message: error),
      if (catchLine != null)
        CatchText(
          catchLine,
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.secondary,
          align: TextAlign.center,
          maxLines: 1,
        ),
    ];
    return EventDockContent(
      primary: CatchDockAction(
        key: buttonKey,
        label: label,
        onPressed: onPressed,
        loading: isLoading,
        accentColor: buttonAccentColor,
      ),
      summary: leadingContent,
      header: header.isEmpty
          ? null
          : CatchStack(gap: CatchStackGap.g8, children: header),
      footer: footnote == null
          ? null
          : CatchText(
              footnote,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.tertiary,
              align: TextAlign.center,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = this.content;
    return CatchDock(
      primary: content.primary,
      summary: content.summary,
      header: content.header,
      footer: content.footer,
    );
  }
}

class EventPriceText extends StatelessWidget {
  const EventPriceText({
    super.key,
    required this.price,
    this.note,
    this.warn = false,
  });

  final String price;

  /// The line under the price: "a place" by default, or a scarcity note in
  /// the warning tone when [warn] is true.
  final String? note;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      gap: CatchStackGap.g2,
      children: [
        CatchText(price, variant: CatchTextVariant.titleRow, numeric: true),
        CatchText(
          note ?? context.l10n.eventPagePerPlace,
          variant: CatchTextVariant.bodyMeta,
          tone: warn ? CatchTextTone.warning : CatchTextTone.secondary,
          maxLines: 1,
        ),
      ],
    );
  }
}

class WaitlistOfferNotice extends StatelessWidget {
  const WaitlistOfferNotice({
    super.key,
    required this.expiresAt,
    required this.isDeclining,
    required this.onDecline,
  });

  final DateTime? expiresAt;
  final bool isDeclining;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final expiresLabel = expiresAt == null
        ? context.l10n.eventsEventDetailCtaVisiblecopyOfferActive
        : context.l10n.eventsEventDetailCtaVisiblecopyUntilTime(
            time: EventFormatters.time(expiresAt!),
          );
    return CatchStack(
      gap: CatchStackGap.g2,
      children: [
        CatchText(
          expiresLabel,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
          maxLines: 1,
        ),
        CatchButton.text(
          label: isDeclining
              ? context.l10n.eventsEventDetailCtaLabelDeclining
              : context.l10n.eventsEventDetailCtaLabelDecline,
          onPressed: onDecline,
          tone: CatchButtonTone.neutral,
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

class EventDockStatusText extends StatelessWidget {
  const EventDockStatusText({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      align: CatchStackAlign.center,
      children: [
        CatchIcon(icon, size: CatchIconSize.md),
        Flexible(
          child: CatchText(
            label,
            variant: CatchTextVariant.titleRow,
            maxLines: 2,
          ),
        ),
      ],
    );
  }
}
