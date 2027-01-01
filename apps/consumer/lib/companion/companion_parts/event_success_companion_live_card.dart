part of '../event_success_companion_screen.dart';

/// Informational preview of what the host will guide the attendee through
/// once check-in opens. Opt-out controls live on the at-event cards instead.
class PreCheckInPlanningCard extends StatelessWidget {
  const PreCheckInPlanningCard({
    super.key,
    required this.microPodsEnabled,
    required this.guidedRotationsEnabled,
    required this.liveRevealEnabled,
    required this.socialMissionsEnabled,
    required this.wingmanRequestsEnabled,
  });

  final bool microPodsEnabled;
  final bool guidedRotationsEnabled;
  final bool liveRevealEnabled;
  final bool socialMissionsEnabled;
  final bool wingmanRequestsEnabled;

  @override
  Widget build(BuildContext context) {
    final entries = <CompanionPreviewText>[
      if (microPodsEnabled)
        CompanionPreviewText(
          icon: CatchIcons.people,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextSmallStarterGroupWhen,
        ),
      if (guidedRotationsEnabled)
        CompanionPreviewText(
          icon: CatchIcons.swap,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextTimedPartnerRotationsDuring,
        ),
      if (liveRevealEnabled)
        CompanionPreviewText(
          icon: CatchIcons.instant,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextSynchronizedPartnerRevealsAs,
        ),
      if (socialMissionsEnabled)
        CompanionPreviewText(
          icon: CatchIcons.chat,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextLiveConversationPromptsFrom,
        ),
      if (wingmanRequestsEnabled)
        CompanionPreviewText(
          icon: CatchIcons.support,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextYouCanAskThe,
        ),
    ];
    final l10n = context.l10n;
    return CompanionStageSurface.card(
      icon: CatchIcons.eventConfirmed,
      kicker: l10n.eventSuccessEventSuccessCompanionLiveCardsLabelPreview,
      title: l10n.eventSuccessEventSuccessCompanionLiveCardsTextWhatWeLlGuide,
      body: l10n
          .eventSuccessEventSuccessCompanionLiveCardsTextLivePartnerAndGroup,
      children: [
        if (entries.isNotEmpty)
          CatchSection(dividers: CatchSectionPlacement.none, children: entries),
      ],
    );
  }
}

/// One thing the host will guide the guest through.
class CompanionPreviewText extends StatelessWidget {
  const CompanionPreviewText({
    super.key,
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return CatchIndexRow(
      title: text,
      titleMaxLines: 3,
      icon: icon,
      density: CatchIndexRowSize.compact,
      onTap: null,
      end: const CatchRowEnd.none(),
    );
  }
}

/// Whether the host puts this guest in groups or pairs.
class IncludeMeField extends StatelessWidget {
  const IncludeMeField({
    super.key,
    required this.label,
    required this.included,
    required this.busy,
    required this.onChanged,
  });

  final String label;
  final bool included;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      children: [
        CatchSettingRow(
          title: label,
          value: included,
          contract: CatchContractConstraints
              .mobileFormStateEventSuccessLiveCardIncluded,
          onChanged: busy ? null : onChanged,
        ),
      ],
    );
  }
}

@immutable
class SelfCheckInActionState {
  const SelfCheckInActionState({this.isCheckingIn = false});

  final bool isCheckingIn;
}

class SelfCheckInCard extends StatefulWidget {
  const SelfCheckInCard({
    super.key,
    required this.event,
    required this.actionState,
    required this.onSelfCheckIn,
  });

  final Event event;
  final SelfCheckInActionState actionState;
  final Future<void> Function(String venueSessionToken) onSelfCheckIn;

  @override
  State<SelfCheckInCard> createState() => _SelfCheckInCardState();
}

class _SelfCheckInCardState extends State<SelfCheckInCard> {
  bool _checkingIn = false;

  @override
  Widget build(BuildContext context) {
    final busy = widget.actionState.isCheckingIn || _checkingIn;
    final l10n = context.l10n;
    return CompanionStageSurface.card(
      icon: CatchIcons.qrCode,
      kicker: l10n.eventSuccessEventSuccessCompanionLiveCardsLabelArrival,
      title: l10n.eventSuccessEventSuccessCompanionLiveCardsTextArrivalCheckIn,
      body: l10n.eventSuccessEventSuccessCompanionLiveCardsTextConfirmYouAreAt,
      children: [
        CatchButton(
          label: l10n.eventSuccessEventSuccessCompanionLiveCardsLabelScanHostQr,
          leading: CatchIcon(CatchIcons.scanQr),
          status: (busy) ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          onPressed: busy ? null : () => _scanHostQr(context),
          fullWidth: true,
        ),
        CatchButton(
          label: l10n.eventSuccessEventSuccessCompanionLiveCardsLabelCheckIn,
          variant: CatchButtonVariant.quiet,
          status: (busy) ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          onPressed: busy ? null : () => _scanHostQr(context),
          fullWidth: true,
        ),
      ],
    );
  }

  Future<void> _scanHostQr(BuildContext context) async {
    final venueSessionToken = await showCatchBottomSheet<String>(
      context: context,
      builder: (context) =>
          EventCheckInQrScannerSheet(eventId: widget.event.id),
    );
    if (venueSessionToken != null && context.mounted) {
      await _checkIn(venueSessionToken);
    }
  }

  Future<void> _checkIn(String venueSessionToken) async {
    setState(() => _checkingIn = true);
    try {
      // provider-graph: ownership-widget-async-callback:_SelfCheckInCardState._checkIn:await:widget.onSelfCheckIn watch CAT156 -- Existing bounded review signal at _SelfCheckInCardState._checkIn (await:widget.onSelfCheckIn). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onSelfCheckIn(venueSessionToken);
    } finally {
      if (mounted) setState(() => _checkingIn = false);
    }
  }
}
