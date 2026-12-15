import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

/// Keys the booking flow's sheets expose to tests.
abstract final class EventBookSheetKeys {
  static const confirm = ValueKey<String>('event_book_sheet.confirm');
}

/// The Book sheet the dock opens: the event, the place the guest is booking
/// and its price, then one action. It returns true when the guest confirms;
/// the dock then runs the booking path it already had, unchanged.
class EventBookSheet extends StatelessWidget {
  const EventBookSheet({
    super.key,
    required this.event,
    this.price,
    this.placesNote,
    this.phoneNumber,
  });

  final Event event;

  /// The formatted price of one place, or null when it is free.
  final String? price;

  /// How many places are left, when that is worth saying.
  final String? placesNote;

  /// The guest's own verified number, shown so they know where updates go.
  final String? phoneNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final price = this.price;
    final phoneNumber = this.phoneNumber?.trim();
    return CatchSheet.standard(
      title: l10n.eventBookSheetTitle(title: event.title),
      subtitle: [
        event.longDateLabel,
        event.timeRangeLabel,
        if (event.locationName.trim().isNotEmpty) event.locationName,
      ].join(' · '),
      pinFooter: true,
      footer: CatchButton.sheet(
        key: EventBookSheetKeys.confirm,
        role: CatchButtonEmphasis.commit,
        label: price == null
            ? l10n.eventBookSheetConfirmFree
            : l10n.eventBookSheetPay(price: price),
        onPressed: () => Navigator.of(context).pop(true),
      ),
      child: CatchSection.fieldRows(
        children: [
          CatchField.read(
            copy: catchFieldCopy(l10n),
            title: l10n.eventBookSheetPlace,
            valueText: price ?? l10n.eventBookSheetFree,
            body: placesNote,
          ),
          if (phoneNumber != null && phoneNumber.isNotEmpty)
            CatchField.read(
              copy: catchFieldCopy(l10n),
              title: l10n.eventBookSheetNumber,
              valueText: phoneNumber,
            ),
        ],
      ),
    );
  }
}

/// Opens the Book sheet and resolves to whether the guest confirmed.
Future<bool> showEventBookSheet(
  BuildContext context, {
  required Event event,
  String? price,
  String? placesNote,
  String? phoneNumber,
}) async {
  final confirmed = await showCatchBottomSheet<bool>(
    context: context,
    builder: (_) => EventBookSheet(
      event: event,
      price: price,
      placesNote: placesNote,
      phoneNumber: phoneNumber,
    ),
  );
  return confirmed ?? false;
}

/// The price the Book sheet shows for one place, or null when it is free.
String? eventBookSheetPrice(Event event, int priceInPaise) => priceInPaise > 0
    ? EventFormatters.priceInPaise(priceInPaise, currencyCode: event.currency)
    : null;
