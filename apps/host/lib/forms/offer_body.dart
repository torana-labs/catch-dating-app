import 'package:catch_forms/domain/forms/host_event_offer.dart';
import 'package:catch_host_app/forms/offer_request_section.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An event's start in the device's zone, with its zone name.
String hostOfferTime(DateTime at) {
  final local = at.toLocal();
  return '${AppTimeFormatters.dateTime(local)} ${local.timeZoneName}';
}

/// An offer's status in the host's words.
String hostOfferStatusText(AppLocalizations l10n, HostOfferStatus? status) =>
    switch (status) {
      HostOfferStatus.draft => l10n.hostFormsOfferStatusDraft,
      HostOfferStatus.offered => l10n.hostFormsOfferStatusOffered,
      HostOfferStatus.withdrawn => l10n.hostFormsOfferStatusWithdrawn,
      HostOfferStatus.expired => l10n.hostFormsOfferStatusExpired,
      null => l10n.hostFormsOfferStatusUnknown,
    };

/// The longest reference or note the payment check records.
const hostOfferReferenceLimit = 240;

/// Offering a place in board order: which event (or a new one), then what
/// the offer needs (people added to People, the event's terms, payment
/// links), the ready offer with what it does not do, the offers made with
/// Refresh, and an offer already made with its WhatsApp message, payment
/// check and admission.
class HostOfferBody extends StatelessWidget {
  const HostOfferBody({
    super.key,
    required this.state,
    required this.bankChecked,
    required this.onChoose,
    required this.onLoadMoreEvents,
    required this.onAddToPeople,
    required this.onOpenSettings,
    required this.onPersonalLink,
    required this.onOpenExisting,
    required this.onPrepareMessage,
    required this.onOpenWhatsapp,
    required this.onCopyMessage,
    required this.onSendRequest,
    required this.onReference,
    required this.onManualNote,
    required this.onBankChecked,
    required this.onAdmit,
    required this.onRetry,
    this.onChangeEvent,
    this.onCreateEvent,
    this.onRefreshOffers,
    this.onCloseExisting,
  });

  final HostOfferState state;

  /// The host has checked the bank receipt for a manual payment.
  final bool bankChecked;
  final ValueChanged<HostOfferEvent> onChoose;
  final VoidCallback onLoadMoreEvents;
  final ValueChanged<String> onAddToPeople;
  final VoidCallback onOpenSettings;
  final void Function(String contactId, String link) onPersonalLink;
  final ValueChanged<Map<String, Object?>> onOpenExisting;
  final VoidCallback onPrepareMessage;
  final VoidCallback onOpenWhatsapp;
  final VoidCallback onCopyMessage;
  final VoidCallback onSendRequest;
  final ValueChanged<String> onReference;
  final ValueChanged<String> onManualNote;
  final ValueChanged<bool> onBankChecked;
  final VoidCallback onAdmit;
  final VoidCallback onRetry;

  /// Clears the chosen event to choose another.
  final VoidCallback? onChangeEvent;

  /// Makes a new event and offers it; null hides Create event.
  final VoidCallback? onCreateEvent;

  /// Reads the offers made for this event again.
  final VoidCallback? onRefreshOffers;

  /// Goes back from an open offer to every offer made.
  final VoidCallback? onCloseExisting;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = state.event;
    final selected = state.selected;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (state.events.isEmpty && state.eventsFailed)
          CatchSection.failed(
            key: const ValueKey<String>('host-offer-events-failed'),
            title: l10n.hostFormsOfferWhichEvent,
            message: l10n.hostPeopleComposeErrorTitle,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          )
        else if (state.events.isEmpty && state.stage == HostOfferStage.loading)
          CatchSection.loading(title: l10n.hostFormsOfferWhichEvent)
        else if (state.events.isEmpty && !state.stale)
          CatchSection(
            key: const ValueKey<String>('host-offer-no-events'),
            title: l10n.hostFormsOfferWhichEvent,
            whenEmpty: switch (onCreateEvent) {
              null => CatchEmptyReason.fillsItself(
                title: l10n.emptyOfferWhichEventTitle,
              ),
              final onCreateEvent => CatchEmptyReason.needsFirst(
                title: l10n.emptyOfferWhichEventTitle,
                action: CatchEmptyAction(
                  key: const ValueKey<String>('host-offer-create-event'),
                  label: l10n.hostEventsNew,
                  onPressed: onCreateEvent,
                ),
              ),
            },
            children: const [],
          ),
        if (CatchFilled.of(state.events) case final events?)
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.hostFormsOfferWhichEvent,
                variant: CatchTextVariant.labelAction,
              ),
              if (state.canChangeEvent &&
                  event != null &&
                  onChangeEvent != null)
                CatchButton(
                  key: const ValueKey<String>('host-offer-change-event'),
                  label: l10n.hostEventOfferChangeEvent,
                  variant: CatchButtonVariant.quiet,
                  size: CatchButtonSize.sm,
                  onPressed: state.busy ? null : onChangeEvent,
                ),
              for (final option in events)
                CatchChoiceTile(
                  key: ValueKey<String>('host-offer-event-${option.id}'),
                  variant: CatchChoiceTileVariant.row,
                  title: option.name?.trim().isNotEmpty == true
                      ? option.name!.trim()
                      : l10n.hostFormsOfferUntitledEvent,
                  subtitle: hostOfferTime(option.startsAt),
                  contract: CatchContractConstraints
                      .commitEventOffersCallablePayloadEventId,
                  selected: option.id == event?.id,
                  onTap: state.busy
                      ? null
                      : () {
                          if (option.id != event?.id) onChoose(option);
                        },
                ),
              if (state.eventsFailed)
                CatchSection.failed(
                  key: const ValueKey<String>('host-offer-events-failed'),
                  message: l10n.loadFailedMoreEvents,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: onRetry,
                )
              else if (state.canLoadMoreEvents)
                CatchButton(
                  label: l10n.hostFormsOfferMoreEvents,
                  variant: CatchButtonVariant.quiet,
                  size: CatchButtonSize.sm,
                  status: state.progress == HostOfferProgress.events
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: state.busy ? null : onLoadMoreEvents,
                ),
              if (onCreateEvent != null && event == null)
                CatchButton(
                  key: const ValueKey<String>('host-offer-create-event'),
                  label: l10n.hostsHostEventsListLabelNewEvent,
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  leading: CatchIcon(CatchIcons.add),
                  status: state.creatingEvent
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: state.busy || state.creatingEvent
                      ? null
                      : onCreateEvent,
                ),
            ],
          ),
        if (CatchFilled.of(state.missing) case final missing?
            when state.stage == HostOfferStage.needsContact)
          CatchSection(
            title: l10n.hostFormsOfferNeedsContactTitle,
            kicker: l10n.hostFormsOfferNeedsContact,
            children: [
              for (final person in missing)
                CatchIndexRow(
                  key: ValueKey<String>('host-offer-missing-${person.id}'),
                  title: person.name ?? l10n.hostFormsAnonymous,
                  onTap: null,
                  density: CatchIndexRowSize.compact,
                  end: CatchRowEnd.action(
                    label: l10n.hostPeopleAdd,
                    semanticLabel: l10n.hostFormsResponseAddToPeople,
                    onPressed: state.busy
                        ? null
                        : () => onAddToPeople(person.id),
                  ),
                ),
            ],
          ),
        if (state.stage == HostOfferStage.needsSettings)
          CatchNotice.inline(
            body: l10n.hostFormsOfferNeedsSettings,
            tone: CatchNoticeTone.neutral,
            action: CatchNoticeAction(
              label: l10n.hostFormsOfferOpenSettings,
              onPressed: state.busy ? null : onOpenSettings,
            ),
          ),
        if (CatchFilled.of(state.personal) case final personal?
            when state.stage == HostOfferStage.personalLinks)
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              for (final person in personal)
                CatchField.input(
                  key: ValueKey<String>('host-offer-link-${person.id}'),
                  copy: catchFieldCopy(l10n),
                  title: l10n.hostFormsOfferPaymentLink(
                    name: person.name ?? l10n.hostFormsAnonymous,
                  ),
                  keyboardType: TextInputType.url,
                  contractExemption:
                      'An organizer-owned HTTPS link for this person; the '
                      'offer command validates it and no charge is started.',
                  onChanged: (value) => onPersonalLink(person.id, value),
                ),
            ],
          ),
        if (state.stage == HostOfferStage.review)
          _HostOfferReview(state: state),
        if (state.issued &&
            (state.stage == HostOfferStage.existing ||
                state.stage == HostOfferStage.review))
          CatchText(
            key: const ValueKey<String>('host-offer-issued'),
            l10n.hostEventOfferIssued,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (CatchFilled.of(state.existing) case final existing?
            when state.stage == HostOfferStage.existing)
          CatchSection(
            title: l10n.hostFormsOfferExistingTitle,
            action: onRefreshOffers == null
                ? null
                : CatchSectionAction(
                    label: l10n.hostEventOfferRefresh,
                    onPressed: state.busy ? null : onRefreshOffers,
                  ),
            children: [
              for (final offer in existing)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-offer-existing-${offer.item['offerId']}',
                  ),
                  title: offer.name ?? l10n.hostFormsAnonymous,
                  end: CatchRowEnd.value(
                    hostOfferStatusText(l10n, offer.status),
                  ),
                  onTap: state.busy ? null : () => onOpenExisting(offer.item),
                  density: CatchIndexRowSize.compact,
                ),
            ],
          ),
        if (state.stage == HostOfferStage.selected &&
            selected != null &&
            state.canCloseExisting &&
            onCloseExisting != null)
          CatchButton(
            key: const ValueKey<String>('host-offer-close-existing'),
            label: l10n.hostEventOfferExisting,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.sm,
            leading: CatchIcon(CatchIcons.back),
            onPressed: state.busy ? null : onCloseExisting,
          ),
        if (state.stage == HostOfferStage.selected && selected != null)
          _HostOfferSelected(
            selected: selected,
            busy: state.busy,
            bankChecked: bankChecked,
            onPrepareMessage: onPrepareMessage,
            onOpenWhatsapp: onOpenWhatsapp,
            onCopyMessage: onCopyMessage,
            onSendRequest: onSendRequest,
            onReference: onReference,
            onManualNote: onManualNote,
            onBankChecked: onBankChecked,
            onAdmit: onAdmit,
          ),
        // The events say so themselves, in outline or on their button.
        if (state.progress case final progress?
            when progress != HostOfferProgress.events)
          CatchText(
            key: const ValueKey<String>('host-offer-progress'),
            switch (progress) {
              HostOfferProgress.events => l10n.hostEventOfferLoadingEvents,
              HostOfferProgress.preparing => l10n.hostEventOfferPreparing,
              HostOfferProgress.existing => l10n.hostEventOfferLoadingExisting,
              HostOfferProgress.message => l10n.hostEventOfferPreparingMessage,
            },
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          )
        else if (state.stage == HostOfferStage.loading && event != null)
          CatchText(
            l10n.hostFormsOfferLoading,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (state.stale || (state.failed && !state.eventsFailed))
          CatchNotice.inline(
            body: state.stale
                ? l10n.hostFormsOfferStale
                : l10n.hostFormsOfferFailed,
            tone: CatchNoticeTone.danger,
            action: state.canRetry
                ? CatchNoticeAction(
                    label: l10n.hostFormsTryAgain,
                    onPressed: state.busy ? null : onRetry,
                  )
                : null,
          ),
      ],
    );
  }
}

/// The ready offer: who gets it, until when the place is held, the cost,
/// and whether it was sent.
class _HostOfferReview extends StatelessWidget {
  const _HostOfferReview({required this.state});

  final HostOfferState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final expiresAt = state.expiresAt;
    final amount = state.amount;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        if (CatchFilled.of(state.recipients) case final recipients?)
          CatchSection(
            title: l10n.hostFormsOfferWhoGetsIt,
            children: [
              for (final name in recipients)
                CatchIndexRow(
                  title: name,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                  density: CatchIndexRowSize.compact,
                  leading: CatchAvatar.system(
                    size: CatchAvatarSize.sm,
                    name: name,
                  ),
                ),
            ],
          ),
        CatchStack(
          gap: CatchStackGap.g6,
          children: [
            if (expiresAt != null)
              CatchText(
                l10n.hostFormsOfferHeldUntil(when: hostOfferTime(expiresAt)),
              ),
            CatchText(
              amount == null
                  ? l10n.hostFormsOfferCostUnknown
                  : l10n.hostFormsOfferCost(amount: amount),
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
            CatchText(
              key: const ValueKey<String>('host-offer-no-reservation'),
              l10n.hostEventOfferNoReservation,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (state.sent)
          CatchNotice.inline(
            body: l10n.hostFormsOfferSent,
            tone: CatchNoticeTone.success,
          )
        else if (state.sendFailed)
          CatchNotice.inline(
            body: l10n.hostFormsOfferSendFailed,
            tone: CatchNoticeTone.danger,
          ),
      ],
    );
  }
}

/// An offer already made: its status, the WhatsApp message as the person
/// will get it, the payment check and letting them in.
class _HostOfferSelected extends StatelessWidget {
  const _HostOfferSelected({
    required this.selected,
    required this.busy,
    required this.bankChecked,
    required this.onPrepareMessage,
    required this.onOpenWhatsapp,
    required this.onCopyMessage,
    required this.onSendRequest,
    required this.onReference,
    required this.onManualNote,
    required this.onBankChecked,
    required this.onAdmit,
  });

  final HostOfferSelected selected;
  final bool busy;
  final bool bankChecked;
  final VoidCallback onPrepareMessage;
  final VoidCallback onOpenWhatsapp;
  final VoidCallback onCopyMessage;
  final VoidCallback onSendRequest;
  final ValueChanged<String> onReference;
  final ValueChanged<String> onManualNote;
  final ValueChanged<bool> onBankChecked;
  final VoidCallback onAdmit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = selected.name ?? l10n.hostFormsAnonymous;
    final message = selected.message;
    final manual = selected.manual;
    final admission = selected.admission;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchText(
          l10n.hostFormsOfferStatusLine(
            status: hostOfferStatusText(l10n, selected.status),
            when: hostOfferTime(selected.expiresAt),
          ),
        ),
        if (selected.signedInAt case final at?)
          CatchText(
            key: const ValueKey<String>('host-offer-signed-in'),
            l10n.hostFormsOfferSignedIn(name: name, when: hostOfferTime(at)),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (selected.status == HostOfferStatus.offered)
          CatchStack(
            gap: CatchStackGap.g6,
            children: [
              CatchText(
                l10n.hostFormsOfferOnWhatsapp(name: name),
                variant: CatchTextVariant.labelKicker,
                tone: CatchTextTone.secondary,
              ),
              CatchText(
                key: const ValueKey<String>('host-offer-handoff-disclosure'),
                l10n.hostEventOfferHandoffDisclosure,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
              if (message != null) ...[
                CatchChatBubble(
                  text: message,
                  variant: CatchChatBubbleVariant.mine,
                ),
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  equal: true,
                  children: [
                    CatchButton(
                      label: l10n.hostFormsOfferOpenWhatsapp,
                      leading: CatchIcon(CatchIcons.send),
                      size: CatchButtonSize.md,
                      fullWidth: true,
                      onPressed: busy || !selected.canOpenWhatsapp
                          ? null
                          : onOpenWhatsapp,
                    ),
                    CatchButton(
                      label: l10n.hostFormsOfferCopyMessage,
                      leading: CatchIcon(CatchIcons.copy),
                      variant: CatchButtonVariant.secondary,
                      size: CatchButtonSize.md,
                      fullWidth: true,
                      onPressed: busy ? null : onCopyMessage,
                    ),
                  ],
                ),
                if (selected.copied || selected.openFailed)
                  CatchText(
                    selected.copied
                        ? l10n.hostFormsOfferMessageCopied
                        : l10n.hostFormsOfferWhatsappFailed,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
              ] else if (selected.blocked)
                CatchNotice.inline(
                  body: l10n.hostFormsOfferMessageBlocked,
                  tone: CatchNoticeTone.warning,
                )
              else
                CatchButton(
                  key: const ValueKey<String>('host-offer-prepare-message'),
                  label: l10n.hostFormsOfferPrepareMessage,
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.md,
                  onPressed: busy ? null : onPrepareMessage,
                ),
            ],
          ),
        if (selected.paymentRequest case final request?)
          HostOfferRequestSection(
            name: name,
            view: request,
            busy: busy,
            onSend: onSendRequest,
          ),
        if (manual != null)
          _HostOfferManual(
            manual: manual,
            bankChecked: bankChecked,
            onReference: onReference,
            onNote: onManualNote,
            onBankChecked: onBankChecked,
          ),
        if (admission != null)
          _HostOfferAdmission(admission: admission, onAdmit: onAdmit),
      ],
    );
  }
}

/// The manual payment check: the guest's reference, the host's note and
/// their word that the bank shows the money.
class _HostOfferManual extends StatelessWidget {
  const _HostOfferManual({
    required this.manual,
    required this.bankChecked,
    required this.onReference,
    required this.onNote,
    required this.onBankChecked,
  });

  final HostOfferManual manual;
  final bool bankChecked;
  final ValueChanged<String> onReference;
  final ValueChanged<String> onNote;
  final ValueChanged<bool> onBankChecked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostFormsOfferPaymentTitle,
      kicker: l10n.hostFormsOfferPaymentKicker,
      dividers: CatchSectionPlacement.none,
      children: [
        if (manual.status == HostManualPaymentStatus.none) ...[
          CatchField.input(
            key: const ValueKey<String>('host-offer-reference'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostFormsOfferPaymentReference,
            maxLength: hostOfferReferenceLimit,
            contractExemption:
                'Only a reference string is recorded; no URL or payment '
                'token.',
            onChanged: onReference,
          ),
        ] else if (manual.status ==
            HostManualPaymentStatus.evidenceSubmitted) ...[
          CatchText(
            l10n.hostFormsOfferPaymentEvidence(
              reference: manual.reference ?? '',
            ),
          ),
          CatchField.input(
            key: const ValueKey<String>('host-offer-review-note'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostFormsOfferPaymentNote,
            maxLength: hostOfferReferenceLimit,
            contractExemption: 'Host manual review note only.',
            onChanged: manual.busy ? null : onNote,
          ),
          CatchField.toggle(
            copy: catchFieldCopy(l10n),
            title: l10n.hostFormsOfferPaymentChecked,
            value: bankChecked,
            contractExemption:
                'Explicit Host attestation after checking the bank receipt.',
            onChanged: manual.busy ? null : onBankChecked,
          ),
        ] else if (manual.status ==
            HostManualPaymentStatus.hostAttestedReceived) ...[
          CatchText(
            l10n.hostFormsOfferPaymentReceived,
            tone: CatchTextTone.success,
          ),
        ] else ...[
          CatchText(
            l10n.hostFormsOfferPaymentRejected,
            tone: CatchTextTone.warning,
          ),
        ],
        if (manual.status == HostManualPaymentStatus.none ||
            manual.status == HostManualPaymentStatus.evidenceSubmitted)
          CatchText(
            l10n.hostEventOfferNoReservation,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (manual.failed)
          CatchNotice.inline(
            body: l10n.hostFormsOfferFailed,
            tone: CatchNoticeTone.danger,
          ),
      ],
    );
  }
}

/// Letting the offered person in: check the place, then confirm.
class _HostOfferAdmission extends StatelessWidget {
  const _HostOfferAdmission({required this.admission, required this.onAdmit});

  final HostOfferAdmission admission;
  final VoidCallback onAdmit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostFormsOfferLetInTitle,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchText(switch (admission.phase) {
          HostOfferAdmissionPhase.check => l10n.hostFormsOfferLetInCheck,
          HostOfferAdmissionPhase.ready => l10n.hostFormsOfferLetInReady,
          HostOfferAdmissionPhase.keep => l10n.hostFormsOfferLetInKeep,
          HostOfferAdmissionPhase.saved ||
          HostOfferAdmissionPhase.again => l10n.hostFormsOfferLetInSaved,
          HostOfferAdmissionPhase.done => l10n.hostFormsOfferLetInDone,
        }, tone: CatchTextTone.secondary),
        if (admission.blocker case final blocker?)
          CatchNotice.inline(body: blocker, tone: CatchNoticeTone.danger),
        if (admission.failed)
          CatchNotice.inline(
            key: const ValueKey<String>('host-offer-admission-error'),
            body: admission.error ?? l10n.hostFormsOfferFailed,
            tone: CatchNoticeTone.danger,
          ),
        if (admission.phase != HostOfferAdmissionPhase.done)
          CatchStack(
            direction: CatchStackDirection.row,
            children: [
              CatchButton(
                key: const ValueKey<String>('host-offer-admit'),
                label: switch (admission.phase) {
                  HostOfferAdmissionPhase.check =>
                    l10n.hostFormsOfferLetInCheckAction,
                  HostOfferAdmissionPhase.again =>
                    l10n.hostFormsOfferLetInAgainAction,
                  HostOfferAdmissionPhase.saved => l10n.hostFormsTryAgain,
                  _ => l10n.hostFormsLetIn,
                },
                variant: CatchButtonVariant.secondary,
                size: CatchButtonSize.md,
                status: admission.busy
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: admission.busy ? null : onAdmit,
              ),
            ],
          ),
      ],
    );
  }
}
