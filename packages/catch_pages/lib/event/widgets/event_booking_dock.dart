import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What a booking dock shows: its actions and the lines around them. A
/// screen puts it in the [CatchDock] of its dock slot.
@immutable
class EventDockContent {
  const EventDockContent({
    required this.primary,
    this.action = EventDetailBookingDockAction.none,
    this.secondary,
    this.summary,
    this.header,
    this.footer,
  });

  final CatchDockAction primary;

  /// What [primary] does.
  final EventDetailBookingDockAction action;
  final CatchDockAction? secondary;
  final Widget? summary;
  final Widget? header;
  final Widget? footer;

  /// Whether [primary] gives a place or a request back.
  bool get leaves =>
      action == EventDetailBookingDockAction.cancelBooking ||
      action == EventDetailBookingDockAction.leaveWaitlist;
}

/// The event page's booking bar: what a place costs and one action, or the
/// answer to an offered place.
class EventBookingDock extends StatelessWidget {
  const EventBookingDock({
    super.key,
    required this.label,
    required this.onPressed,
    this.action = EventDetailBookingDockAction.none,
    this.secondary,
    this.price,
    this.buttonKey,
    this.isLoading = false,
    this.note,
    this.footnote,
    this.errorMessage,
    this.upsell,
  });

  final String label;
  final VoidCallback? onPressed;
  final EventDetailBookingDockAction action;
  final CatchDockAction? secondary;
  final EventPagePrice? price;
  final Key? buttonKey;
  final bool isLoading;

  /// Why the action is not there, over it.
  final String? note;
  final String? footnote;
  final String? errorMessage;

  /// Paid membership offer shown above the dock when it would help.
  final Widget? upsell;

  /// What this dock shows, for a screen's dock slot.
  EventDockContent get content {
    final error = errorMessage;
    final note = this.note;
    final footnote = this.footnote;
    final header = [
      ?upsell,
      if (error != null) CatchBanner.error(message: error),
      if (note != null)
        CatchText(
          note,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
        ),
    ];
    return EventDockContent(
      primary: CatchDockAction(
        key: buttonKey,
        label: label,
        onPressed: onPressed,
        loading: isLoading,
      ),
      action: action,
      secondary: secondary,
      summary: switch (price) {
        final price? => EventPriceText(price: price),
        null => null,
      },
      header: header.isEmpty
          ? null
          : CatchStack(gap: CatchStackGap.g8, children: header),
      footer: footnote == null
          ? null
          : CatchText(
              footnote,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.tertiary,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = this.content;
    return CatchDock(
      primary: content.primary,
      secondary: content.secondary,
      summary: content.summary,
      header: content.header,
      footer: content.footer,
    );
  }
}

/// A place's price, over how many are left.
class EventPriceText extends StatelessWidget {
  const EventPriceText({super.key, required this.price});

  final EventPagePrice price;

  @override
  Widget build(BuildContext context) {
    final places = price.places;
    final note = places ?? price.unit;
    return CatchStack(
      gap: CatchStackGap.g2,
      children: [
        CatchText(
          price.label,
          variant: CatchTextVariant.titleRow,
          numeric: true,
        ),
        if (note != null)
          CatchText(
            note,
            variant: CatchTextVariant.bodyMeta,
            tone: places != null && price.scarce
                ? CatchTextTone.warning
                : CatchTextTone.secondary,
            maxLines: 1,
          ),
      ],
    );
  }
}
