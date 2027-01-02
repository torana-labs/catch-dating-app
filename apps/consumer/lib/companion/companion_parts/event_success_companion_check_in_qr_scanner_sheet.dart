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
    return CatchSheet.sections(
      [
        CatchSurface(
          padding: CatchSurfacePadding.none,
          aspect: 1,
          child: EventCheckInQrViewport(
            eventId: widget.eventId,
            onResult: _handleScanResult,
          ),
        ),
      ],
      title: l10n.eventSuccessEventSuccessCompanionLiveCardsTextScanHostQr,
      subtitle: l10n
          .eventSuccessEventSuccessCompanionLiveCardsTextLocationStillVerifiesThe,
      error: _errorText,
      secondary: CatchDockAction(
        label: l10n.eventSuccessEventSuccessCompanionLiveCardsMessageClose,
        onPressed: () => unawaited(Navigator.of(context).maybePop()),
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
        setState(() => _errorText = context.l10n.companionPrintedCode);
      case EventCheckInQrScanResult.matchedVenueSession:
        unawaited(HapticFeedback.lightImpact());
        Navigator.of(context).maybePop(scan.venueSessionToken);
    }
  }
}
