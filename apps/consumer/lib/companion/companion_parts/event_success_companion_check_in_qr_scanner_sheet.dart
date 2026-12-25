part of '../event_success_companion_screen.dart';

Future<String?> showEventVenueSessionScanner({
  required BuildContext context,
  required String eventId,
}) => showCatchBottomSheet<String>(
  context: context,
  builder: (context) => EventCheckInQrScannerSheet(eventId: eventId),
);

class EventCheckInQrScannerSheet extends StatefulWidget {
  const EventCheckInQrScannerSheet({super.key, required this.eventId});

  final String eventId;

  @override
  State<EventCheckInQrScannerSheet> createState() =>
      _EventCheckInQrScannerSheetState();
}

class _EventCheckInQrScannerSheetState
    extends State<EventCheckInQrScannerSheet> {
  String? _errorText;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final errorText = _errorText;
    return CatchSheet.standard(
      title: l10n.eventSuccessEventSuccessCompanionLiveCardsTextScanHostQr,
      glyph: CatchIcons.scanQr,
      trailing: CatchIconAction.icon(
        icon: CatchIcons.close,
        variant: CatchIconActionVariant.plain,
        tooltip: l10n.eventSuccessEventSuccessCompanionLiveCardsMessageClose,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      child: CatchStack(
        children: [
          CatchSurface(
            padding: CatchSurfacePadding.none,
            aspect: 1,
            child: EventCheckInQrViewport(
              eventId: widget.eventId,
              onResult: _handleScanResult,
            ),
          ),
          if (errorText != null)
            CatchNotice.inline(tone: CatchNoticeTone.warning, body: errorText),
          CatchText(
            l10n.eventSuccessEventSuccessCompanionLiveCardsTextLocationStillVerifiesThe,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
    );
  }

  void _handleScanResult(EventCheckInQrScan scan) {
    switch (scan.result) {
      case EventCheckInQrScanResult.ignored:
        return;
      // A guest's own ticket is for the door to scan, not a check-in code.
      case EventCheckInQrScanResult.invalid ||
          EventCheckInQrScanResult.matchedTicket:
        setState(
          () => _errorText = context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyThisIsNotA,
        );
      case EventCheckInQrScanResult.wrongEvent:
        setState(
          () => _errorText = context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyThisQrBelongsTo,
        );
      case EventCheckInQrScanResult.printableJoinOnly:
        setState(
          () => _errorText = context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextLocationStillVerifiesThe,
        );
      case EventCheckInQrScanResult.matchedVenueSession:
        unawaited(HapticFeedback.lightImpact());
        Navigator.of(context).maybePop(scan.venueSessionToken);
    }
  }
}
