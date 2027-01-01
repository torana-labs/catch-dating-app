import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_host_app/door/door_controller.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the host chose to do with a guest who is in.
enum DoorGuestChoice { pay, undo }

/// Opens [guest], who is in, and returns what the host chose, if anything.
/// The sheet follows them: a check-in that has been saved can be undone, and
/// one that someone else undid can't be again.
Future<DoorGuestChoice?> showDoorGuestSheet(
  BuildContext context, {
  required String eventId,
  required bool manage,
  required HostDoorGuest guest,
  required bool mayPay,
}) => showCatchBottomSheet<DoorGuestChoice>(
  context: context,
  builder: (context) => Consumer(
    builder: (context, ref, _) => DoorGuestSheet(
      guest:
          ref
              .watch(doorControllerProvider(eventId, manage: manage))
              .guests
              .where((row) => row.attendeeId == guest.attendeeId)
              .firstOrNull ??
          guest,
      mayPay: mayPay,
    ),
  ),
);

/// One guest who is in: when they came, their places and what they paid, with
/// Record payment and Undo check-in.
class DoorGuestSheet extends StatelessWidget {
  const DoorGuestSheet({super.key, required this.guest, required this.mayPay});

  final HostDoorGuest guest;

  /// Whether this phone may record a payment.
  final bool mayPay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paid = guest.paidMinor ?? 0;
    final undo = CatchDockAction(
      key: const ValueKey<String>('door-guest-undo'),
      label: l10n.doorGuestUndoCheckIn,
      destructive: true,
      // A check-in still on its way can't be undone yet.
      onPressed: guest.canAct && guest.status == HostDoorGuestStatus.checkedIn
          ? () => Navigator.of(context).pop(DoorGuestChoice.undo)
          : null,
    );
    return CatchSheet.sections(
      [
        if (paid > 0)
          CatchSection(
            children: [
              CatchFactRow(
                label: l10n.doorGuestPaidLabel,
                value: formatMinorCurrency(
                  paid,
                  currencyCode: guest.paidCurrency ?? defaultCurrencyCode,
                ),
              ),
            ],
          ),
      ],
      key: const ValueKey<String>('door-guest-sheet'),
      title: guest.name,
      subtitle: hostDoorGuestMeta(context, guest),
      primary: mayPay
          ? CatchDockAction(
              label: l10n.doorPaymentSave,
              onPressed: () => Navigator.of(context).pop(DoorGuestChoice.pay),
            )
          : undo,
      secondary: mayPay ? undo : null,
    );
  }
}
