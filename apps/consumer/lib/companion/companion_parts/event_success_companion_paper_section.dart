part of '../event_success_companion_screen.dart';

/// The companion before the room opens: the guest's ticket as the one
/// spotlight, what to expect below it, and check-in in the dock once it opens.
class CompanionPaperScaffold extends StatelessWidget {
  const CompanionPaperScaffold({
    super.key,
    required this.event,
    required this.plan,
    required this.presentation,
    required this.showSelfCheckIn,
    required this.eventEnded,
    required this.selfCheckInActionState,
    required this.onSelfCheckIn,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessMomentPresentation presentation;
  final bool showSelfCheckIn;
  final bool eventEnded;
  final SelfCheckInActionState selfCheckInActionState;
  final Future<void> Function(String venueSessionToken) onSelfCheckIn;

  @override
  Widget build(BuildContext context) {
    return CompanionScaffold(
      key: const ValueKey('eventSuccessCompanionPaper'),
      format: catchFormatForActivity(event.activityKind),
      title: event.title,
      kicker: context.l10n
          .eventSuccessEventSuccessCompanionSharedTextTitleLocationname29e462(
            title: plan.playbook.title,
            locationName: event.locationName,
          ),
      dock: showSelfCheckIn
          ? CatchDock.custom(
              child: CompanionSelfCheckInSection(
                event: event,
                actionState: selfCheckInActionState,
                onSelfCheckIn: onSelfCheckIn,
              ),
            )
          : null,
      body: CatchScrollView(
        scrollViewKey: EventSuccessCompanionKeys.scrollView,
        child: CatchPageBody.screen(
          variant: CatchPageBodyVariant.fixed,
          lane: CatchPageBodySize.reading,
          children: [
            CompanionPaperNavigationRow(plan: plan),
            CompanionPaperTicket(event: event, plan: plan),
            CompanionExpectationSection(
              event: event,
              plan: plan,
              showSelfCheckIn: showSelfCheckIn,
              eventEnded: eventEnded,
            ),
            if (!showSelfCheckIn)
              CompanionPrivacySection(text: presentation.privacyLine),
          ],
        ),
      ),
    );
  }
}

/// Where the evening stands: the companion's name, the step count and the
/// run of show as a segmented meter.
class CompanionPaperNavigationRow extends StatelessWidget {
  const CompanionPaperNavigationRow({super.key, required this.plan});

  final EventSuccessPlan plan;

  @override
  Widget build(BuildContext context) {
    final totalSteps = math.max(1, plan.playbook.runOfShow.length);
    final activeStep = (plan.activeStepIndex + 1).clamp(1, totalSteps);
    final stepLabel = context.l10n
        .eventSuccessEventSuccessCompanionSharedTextPadleftTotalsteps(
          padLeft: activeStep.toString().padLeft(2, '0'),
          totalSteps: totalSteps,
        );
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          justify: CatchStackJustify.between,
          children: [
            CatchText(
              context
                  .l10n
                  .eventSuccessEventSuccessCompanionSharedTextEventCompanion,
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
            ),
            CatchText(
              stepLabel,
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
              numeric: true,
            ),
          ],
        ),
        CompanionPaperProgressIndicator(
          active: activeStep,
          total: totalSteps,
          label: stepLabel,
        ),
      ],
    );
  }
}

class CompanionPaperProgressIndicator extends StatelessWidget {
  const CompanionPaperProgressIndicator({
    super.key,
    required this.active,
    required this.total,
    this.label = '',
  });

  final int active;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    final count = total.clamp(1, 13);
    return CatchMeter(
      value: active.clamp(0, count),
      max: count,
      label: label,
      variant: CatchMeterVariant.segments,
      color: CatchMeterColor.format,
    );
  }
}

/// The guest's ticket: the event in its colour, the facts, the admit-one
/// code and, once the server signs it, the code to show at the door.
class CompanionPaperTicket extends StatelessWidget {
  const CompanionPaperTicket({
    super.key,
    required this.event,
    required this.plan,
  });

  final Event event;
  final EventSuccessPlan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: _companionSpotlightColor(event),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CompanionPaperTicketHeader(event: event, plan: plan),
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              CompanionPaperTicketRow(
                label: l10n.eventSuccessEventSuccessCompanionSharedLabelWhen,
                value: _paperTicketTime(event),
              ),
              CompanionPaperTicketRow(
                label: l10n.eventSuccessEventSuccessCompanionSharedLabelWhere,
                value: event.locationName,
              ),
              CompanionPaperTicketRow(
                label: l10n.eventSuccessEventSuccessCompanionSharedLabelEntry,
                value: event.isFree
                    ? l10n.eventSuccessEventSuccessCompanionSharedVisiblecopyFree
                    : EventFormatters.priceInPaise(
                        event.priceInPaise,
                        currencyCode: event.currency,
                      ),
              ),
            ],
          ),
          const CompanionPaperTicketDivider(),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g16,
            align: CatchStackAlign.center,
            children: [
              Expanded(child: CompanionPaperTicketText(event: event)),
              const CompanionPaperTicketImage(),
            ],
          ),
          // The guest's own ticket for the door, once the server signs it;
          // nothing when they hold no place or codes are off, and a failed
          // fetch says so with Try again rather than hiding the code.
          Consumer(
            builder: (context, ref, _) {
              final code = catchAsyncStateFromAsyncValue(
                ref.watch(eventTicketCodeProvider(event.id)),
              );
              if (code.error case final error? when code.hasError) {
                return CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                  onRetry: () =>
                      ref.invalidate(eventTicketCodeProvider(event.id)),
                );
              }
              final ticket = code.value;
              if (ticket == null) return const SizedBox.shrink();
              return CatchStack(
                align: CatchStackAlign.center,
                children: [
                  QrImageView(
                    key: const ValueKey<String>('event-ticket-code-qr'),
                    data: ticket.encode(),
                    size: CatchLayout.eventSuccessVenueQrExtent,
                    backgroundColor: CatchTokens.editorialWhite,
                    semanticsLabel: l10n.eventTicketCodeQrLabel,
                  ),
                  CatchText(
                    l10n.eventTicketCodeHint,
                    variant: CatchTextVariant.bodySmall,
                    align: TextAlign.center,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// The ticket's head: "Your ticket today", then the event.
class CompanionPaperTicketHeader extends StatelessWidget {
  const CompanionPaperTicketHeader({
    super.key,
    required this.event,
    required this.plan,
  });

  final Event event;
  final EventSuccessPlan plan;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchText(
          context
              .l10n
              .eventSuccessEventSuccessCompanionSharedTextYourTicketToday,
          variant: CatchTextVariant.labelKicker,
        ),
        CatchText(
          event.title,
          variant: CatchTextVariant.displayLg,
          maxLines: 2,
        ),
        CatchText(
          context.l10n
              .eventSuccessEventSuccessCompanionSharedTextTitleLocationname(
                title: plan.playbook.title,
                locationName: event.locationName,
              ),
          variant: CatchTextVariant.bodySmall,
          maxLines: 1,
        ),
      ],
    );
  }
}

/// One fact on the ticket: a kicker over its value.
class CompanionPaperTicketRow extends StatelessWidget {
  const CompanionPaperTicketRow({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      gap: CatchStackGap.g4,
      children: [
        CatchText(label, variant: CatchTextVariant.labelKicker, maxLines: 1),
        CatchText(value, variant: CatchTextVariant.titleRow, maxLines: 2),
      ],
    );
  }
}

/// The ticket's tear line.
class CompanionPaperTicketDivider extends StatelessWidget {
  const CompanionPaperTicketDivider({super.key});

  @override
  Widget build(BuildContext context) => const CatchTicketDivider();
}

/// Admit one: the guest's place in the room and the ticket's reference.
class CompanionPaperTicketText extends StatelessWidget {
  const CompanionPaperTicketText({super.key, required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final booked = event.bookedCount ?? 0;
    final capacity = event.capacityLimit;
    final label = context.l10n
        .eventSuccessEventSuccessCompanionSharedLabelAdmitOneNoPadleft(
          padLeft: booked.toString().padLeft(2, '0'),
          capacity: capacity,
        );
    return CompanionPaperTicketRow(
      label: label,
      value: _paperTicketCode(event),
    );
  }
}

/// The ticket's mark beside its reference.
class CompanionPaperTicketImage extends StatelessWidget {
  const CompanionPaperTicketImage({super.key});

  @override
  Widget build(BuildContext context) =>
      CatchIcon(CatchIcons.ticket, size: CatchIconSize.lg);
}

/// What to expect tonight, one row each.
class CompanionExpectationSection extends StatelessWidget {
  const CompanionExpectationSection({
    super.key,
    required this.event,
    required this.plan,
    required this.showSelfCheckIn,
    required this.eventEnded,
  });

  final Event event;
  final EventSuccessPlan plan;
  final bool showSelfCheckIn;
  final bool eventEnded;

  @override
  Widget build(BuildContext context) {
    final items = _paperExpectationItems(
      l10n: context.l10n,
      event: event,
      plan: plan,
      showSelfCheckIn: showSelfCheckIn,
      eventEnded: eventEnded,
    );
    return CatchSection(
      title:
          context.l10n.eventSuccessEventSuccessCompanionSharedLabelWhatToExpect,
      dividers: CatchSectionPlacement.none,
      children: [
        for (final item in items) CompanionExpectationRow._(item: item),
      ],
    );
  }
}

class CompanionExpectationRow extends StatelessWidget {
  const CompanionExpectationRow._({required this._item});

  final _PaperExpectationItem _item;

  @override
  Widget build(BuildContext context) {
    return CatchIndexRow(
      title: _item.label,
      titleMaxLines: 3,
      icon: _item.icon,
      density: CatchIndexRowSize.compact,
      onTap: null,
    );
  }
}

/// Who can see the guest's guide.
class CompanionPrivacySection extends StatelessWidget {
  const CompanionPrivacySection({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) =>
      CatchNotice.inline(body: text, icon: CatchIcons.locked);
}

class CompanionSelfCheckInSection extends StatelessWidget {
  const CompanionSelfCheckInSection({
    super.key,
    required this.event,
    required this.actionState,
    required this.onSelfCheckIn,
  });

  final Event event;
  final SelfCheckInActionState actionState;
  final Future<void> Function(String venueSessionToken) onSelfCheckIn;

  @override
  Widget build(BuildContext context) {
    return CatchButton(
      label:
          context.l10n.eventSuccessEventSuccessCompanionSharedLabelIMHereCheck,
      leading: CatchIcon(CatchIcons.location),
      status: (actionState.isCheckingIn)
          ? CatchButtonStatus.loading
          : CatchButtonStatus.idle,
      onPressed: actionState.isCheckingIn
          ? null
          : () => unawaited(_scanAndCheckIn(context)),
      fullWidth: true,
    );
  }

  Future<void> _scanAndCheckIn(BuildContext context) async {
    final venueSessionToken = await showCatchBottomSheet<String>(
      context: context,
      builder: (context) => EventCheckInQrScannerSheet(eventId: event.id),
    );
    if (venueSessionToken != null && context.mounted) {
      await onSelfCheckIn(venueSessionToken);
    }
  }
}
