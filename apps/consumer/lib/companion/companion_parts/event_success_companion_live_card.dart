part of '../event_success_companion_screen.dart';

@immutable
class AssignmentOptOutActionState {
  const AssignmentOptOutActionState({
    required this.optedOut,
    this.isSaving = false,
  });

  final bool optedOut;
  final bool isSaving;

  bool get included => !optedOut;
}

class MicroPodCard extends StatelessWidget {
  const MicroPodCard({
    super.key,
    required this.event,
    required this.assignment,
    required this.peerProfiles,
    required this.peersLoading,
    required this.actionState,
    required this.onIncludeChanged,
  });

  final Event event;
  final EventSuccessAssignment? assignment;
  final List<PublicProfile> peerProfiles;
  final bool peersLoading;
  final AssignmentOptOutActionState actionState;
  final ValueChanged<bool> onIncludeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final assigned = assignment;
    final optedOut = actionState.optedOut;
    final groupSlots =
        assigned?.groupRotationSlots ?? const <EventSuccessGroupRotationSlot>[];
    final profilesByUid = {
      for (final profile in peerProfiles) profile.uid: profile,
    };
    return CompanionStageSurface.card(
      icon: CatchIcons.groups2Outlined,
      kicker: l10n.eventSuccessEventSuccessCompanionLiveCardsLabelStarterGroup,
      title: optedOut
          ? l10n.eventSuccessEventSuccessCompanionLiveCardsTextStarterGroupsPausedFor
          : assigned?.displayTitle ??
                l10n.eventSuccessEventSuccessCompanionLiveCardsTextYourStarterGroupIs,
      body: optedOut
          ? l10n.eventSuccessEventSuccessCompanionLiveCardsTextYouWonTBe
          : assigned?.displaySubtitle ??
                l10n.eventSuccessEventSuccessCompanionLiveCardsTextTheHostWillPublish,
      children: [
        if (assigned != null)
          if (groupSlots.isNotEmpty)
            if (peersLoading)
              CatchBadge(
                label: l10n
                    .eventSuccessEventSuccessCompanionLiveCardsLabelLoadingGroupMembers,
                icon: CatchIcons.hourglassEmptyRounded,
              )
            else
              CatchStack(
                gap: CatchStackGap.g8,
                children: [
                  for (final slot in groupSlots)
                    GroupRotationSlotRow(
                      slot: slot,
                      profilesByUid: profilesByUid,
                    ),
                ],
              )
          else
            PeopleTokenRow(
              countLabel: l10n
                  .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyValue1People(
                    value1: assigned.peerUids.length + 1,
                  ),
              loading: peersLoading,
              loadingLabel: l10n
                  .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyLoadingGroupMembers,
              profiles: peerProfiles,
            ),
        CompanionStageActionSection(
          child: IncludeMeField(
            label: l10n
                .eventSuccessEventSuccessCompanionLiveCardsLabelIncludeMeInStarter,
            included: actionState.included,
            busy: actionState.isSaving,
            onChanged: onIncludeChanged,
          ),
        ),
      ],
    );
  }
}

class RotationScheduleCard extends StatelessWidget {
  const RotationScheduleCard({
    super.key,
    required this.event,
    required this.assignment,
    required this.peerProfiles,
    required this.peersLoading,
    required this.actionState,
    required this.onIncludeChanged,
  });

  final Event event;
  final EventSuccessAssignment? assignment;
  final List<PublicProfile> peerProfiles;
  final bool peersLoading;
  final AssignmentOptOutActionState actionState;
  final ValueChanged<bool> onIncludeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final assigned = assignment;
    final optedOut = actionState.optedOut;
    final profilesByUid = {
      for (final profile in peerProfiles) profile.uid: profile,
    };
    return CompanionStageSurface.card(
      icon: CatchIcons.syncAltRounded,
      kicker:
          l10n.eventSuccessEventSuccessCompanionLiveCardsLabelTimedRotations,
      title: optedOut
          ? l10n.eventSuccessEventSuccessCompanionLiveCardsTextTimedRotationsPausedFor
          : assigned?.displayTitle ??
                l10n.eventSuccessEventSuccessCompanionLiveCardsTextYourRotationScheduleIs,
      body: optedOut
          ? l10n.eventSuccessEventSuccessCompanionLiveCardsTextYouWonTBe
          : assigned?.displaySubtitle ??
                l10n.eventSuccessEventSuccessCompanionLiveCardsTextYourTimedPairingsAppear,
      children: [
        if (assigned != null)
          if (peersLoading)
            CatchBadge(
              label: l10n
                  .eventSuccessEventSuccessCompanionLiveCardsLabelLoadingPartnerNames,
              icon: CatchIcons.hourglassEmptyRounded,
            )
          else
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                for (final entry in rotationScheduleEntries(assigned))
                  switch (entry) {
                    RotationScheduleSlot(:final slot) => RotationSlotRow(
                      slot: slot,
                      peerName:
                          profilesByUid[slot.peerUid]?.name ??
                          l10n.eventSuccessEventSuccessCompanionLiveCardsVisiblecopyPartner,
                      opponentNames: [
                        for (final uid in slot.opponentUids)
                          profilesByUid[uid]?.name ??
                              l10n.eventSuccessCompanionDoublesOpponent,
                      ],
                    ),
                    RotationScheduleBench(:final slot) => BenchSlotRow(
                      slot: slot,
                    ),
                  },
              ],
            ),
        CompanionStageActionSection(
          child: IncludeMeField(
            label: l10n
                .eventSuccessEventSuccessCompanionLiveCardsLabelIncludeMeInTimed,
            included: actionState.included,
            busy: actionState.isSaving,
            onChanged: onIncludeChanged,
          ),
        ),
      ],
    );
  }
}

class LiveStepContextCard extends StatelessWidget {
  const LiveStepContextCard({super.key, required this.step});

  final EventRunOfShowStep? step;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final activeStep = step;
    return CompanionStageSurface.card(
      icon: CatchIcons.locationOnOutlined,
      kicker:
          activeStep?.stage.label ??
          l10n.eventSuccessEventSuccessCompanionLiveCardsLabelLiveCue,
      title: activeStep == null
          ? l10n.eventSuccessEventSuccessCompanionLiveCardsTextEventIsLive
          : activeStep.title,
      body:
          activeStep?.attendeeExperience ??
          l10n.eventSuccessEventSuccessCompanionLiveCardsTextFollowTheHostFor,
    );
  }
}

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
          icon: CatchIcons.groups2Outlined,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextSmallStarterGroupWhen,
        ),
      if (guidedRotationsEnabled)
        CompanionPreviewText(
          icon: CatchIcons.syncAltRounded,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextTimedPartnerRotationsDuring,
        ),
      if (liveRevealEnabled)
        CompanionPreviewText(
          icon: CatchIcons.boltRounded,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextSynchronizedPartnerRevealsAs,
        ),
      if (socialMissionsEnabled)
        CompanionPreviewText(
          icon: CatchIcons.chatBubbleOutlineRounded,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextLiveConversationPromptsFrom,
        ),
      if (wingmanRequestsEnabled)
        CompanionPreviewText(
          icon: CatchIcons.volunteerActivismOutlined,
          text: context
              .l10n
              .eventSuccessEventSuccessCompanionLiveCardsTextYouCanAskThe,
        ),
    ];
    final l10n = context.l10n;
    return CompanionStageSurface.card(
      icon: CatchIcons.eventAvailableOutlined,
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
    );
  }
}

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
    return CatchStack(
      direction: CatchStackDirection.row,
      align: CatchStackAlign.center,
      children: [
        Expanded(child: CatchText(label, variant: CatchTextVariant.titleRow)),
        CatchToggleInput(
          contract: CatchContractConstraints
              .mobileFormStateEventSuccessLiveCardIncluded,
          value: included,
          semanticLabel: label,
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
      icon: CatchIcons.qrCode2Rounded,
      kicker: l10n.eventSuccessEventSuccessCompanionLiveCardsLabelArrival,
      title: l10n.eventSuccessEventSuccessCompanionLiveCardsTextArrivalCheckIn,
      body: l10n.eventSuccessEventSuccessCompanionLiveCardsTextConfirmYouAreAt,
      children: [
        CatchButton(
          label: l10n.eventSuccessEventSuccessCompanionLiveCardsLabelScanHostQr,
          leading: CatchIcon(CatchIcons.qrCodeScannerRounded),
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
