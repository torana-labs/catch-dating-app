import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/access/outmore_booking_block.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:material_ui/material_ui.dart';

/// Booking in the apps for one event: the switch that lets guests book on the
/// event's page, or why it can't go on and the page that fixes it.
class OutmoreBookingSection extends StatefulWidget {
  const OutmoreBookingSection({
    super.key,
    required this.organizer,
    required this.event,
    required this.now,
    required this.mutation,
    required this.onChanged,
    required this.onFix,
  });

  final Organizer organizer;
  final Event event;
  final DateTime now;
  final MutationState<dynamic> mutation;
  final ValueChanged<bool> onChanged;

  /// Opens the page that lifts what blocks booking.
  final ValueChanged<OutmoreBookingFix> onFix;

  @override
  State<OutmoreBookingSection> createState() => _OutmoreBookingSectionState();
}

class _OutmoreBookingSectionState extends State<OutmoreBookingSection> {
  /// What the host just chose, until the event says the same or saving fails.
  bool? _picked;

  static bool _isOpen(Event event) =>
      event.publicRegistrationEnabled &&
      event.publicRegistrationMode != EventPublicRegistrationMode.closed;

  @override
  void didUpdateWidget(OutmoreBookingSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isOpen(widget.event) != _isOpen(oldWidget.event) ||
        widget.mutation.hasError) {
      _picked = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = widget.event;
    final mutation = widget.mutation;
    final open = _isOpen(event);
    // Booking that is open can always be closed.
    final block = open
        ? null
        : outmoreBookingBlock(
            organizer: widget.organizer,
            event: event,
            now: widget.now,
          );
    final fix = block?.fix;
    final paid = event.priceInPaise > 0;
    return CatchSection(
      title: l10n.hostEventsSourcesBookingTitle,
      footer: mutation.hasError
          ? CatchLocalizedErrorBanner.mutation(
              mutation: mutation,
              context: AppErrorContext.event,
            )
          : paid && !open && block == null
          ? CatchText(
              l10n.hostEventsSourcesBookingPaidNote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            )
          : null,
      children: [
        if (block == null)
          CatchSettingRow(
            key: const ValueKey<String>('outmore-booking-switch'),
            title: l10n.hostEventsSourcesBooking,
            support: paid
                ? l10n.hostEventsSourcesBookingPaid
                : l10n.hostEventsSourcesBookingFree,
            value: _picked ?? open,
            contractExemption:
                'Booking is opened and closed by its own command, which reads '
                'the event for the mode.',
            onChanged: (on) {
              if (mutation.isPending) return;
              setState(() => _picked = on);
              widget.onChanged(on);
            },
          )
        else if (fix != null)
          CatchLinkRow(
            key: const ValueKey<String>('outmore-booking-blocked'),
            title: l10n.hostEventsSourcesBlocked,
            support: block.reason(l10n),
            onTap: () => widget.onFix(fix),
          )
        else
          CatchIndexRow(
            key: const ValueKey<String>('outmore-booking-blocked'),
            title: l10n.hostEventsSourcesBlocked,
            meta: block.reason(l10n),
            end: const CatchRowEnd.none(),
            onTap: null,
          ),
      ],
    );
  }
}
