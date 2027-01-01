import 'package:catch_forms/domain/forms/host_event_offer.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_host_app/forms/host_event_time.dart';
import 'package:catch_host_app/forms/offer_request_section.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
    required this.reference,
    required this.manualNote,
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

  /// The payment number and the note as typed so far.
  final String reference;
  final String manualNote;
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
    final create = state.canCreateEvent ? onCreateEvent : null;
    final creating = state.creatingEvent
        ? CatchButtonStatus.loading
        : CatchButtonStatus.idle;
    // Until there is an event to choose, the page says only that.
    if (state.events.isEmpty &&
        event == null &&
        !state.stale &&
        state.createError == null) {
      return CatchDataBody<List<HostOfferEvent>>(
        data: state.failed
            ? CatchData.failed(
                CatchErrorState(
                  title: l10n.hostEventsErrorTitle,
                  message: l10n.hostEventsErrorBody,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: state.canRetry && !state.busy ? onRetry : null,
                ),
              )
            : state.stage == HostOfferStage.loading || state.busy
            ? const CatchData.loading()
            : CatchData.empty(
                CatchEmptyState(
                  icon: CatchIcons.event,
                  title: l10n.hostFormsOfferNoEvents,
                  actions: [
                    if (create != null)
                      CatchButton(
                        key: const ValueKey<String>('host-offer-create-event'),
                        label: l10n.hostsHostEventsListLabelNewEvent,
                        status: creating,
                        onPressed: create,
                      ),
                  ],
                ),
              ),
        sample: hostOfferEventsSample,
        sectionsBuilder: (events) => [
          HostOfferEventPicker(events: events, onChoose: onChoose),
        ],
      );
    }
    return CatchPageBody.sections([
      HostOfferEventPicker(
        events: event == null ? state.events : [event],
        onChoose: event == null ? onChoose : null,
        onChange: state.canChangeEvent && event != null ? onChangeEvent : null,
        onCreate: event == null ? create : null,
        creating: state.creatingEvent,
        createError: event == null ? state.createError : null,
        more: state.canLoadMoreEvents
            ? CatchSectionMore(
                label: l10n.hostFormsOfferMoreEvents,
                status: state.progress == HostOfferProgress.events
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: onLoadMoreEvents,
              )
            : null,
      ),
      if (state.stage == HostOfferStage.loading && event != null)
        CatchSkeleton.content(
          child: _HostOfferReview(
            state: HostOfferState(
              stage: HostOfferStage.review,
              event: event,
              recipients: const [CatchSkeleton.samplePersonName],
              expiresAt: event.startsAt,
            ),
          ),
        ),
      if (state.stage == HostOfferStage.needsContact)
        CatchSection(
          title: l10n.hostFormsOfferNeedsContactTitle,
          footer: CatchText(
            l10n.hostFormsOfferNeedsContact,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            for (final person in state.missing)
              CatchPersonRow(
                key: ValueKey<String>('host-offer-missing-${person.id}'),
                name: person.name ?? l10n.hostFormsAnonymous,
                action: CatchRowEndAction(
                  label: l10n.hostPeopleAdd,
                  semanticLabel: l10n.hostFormsResponseAddToPeople,
                  onPressed: () => onAddToPeople(person.id),
                ),
              ),
          ],
        ),
      if (state.stage == HostOfferStage.needsSettings)
        CatchNotice.inline(
          body: l10n.hostFormsOfferNeedsSettings,
          tone: CatchNoticeTone.neutral,
          actions: [
            CatchNoticeAction(
              label: l10n.hostFormsOfferOpenSettings,
              onPressed: onOpenSettings,
            ),
          ],
        ),
      if (state.stage == HostOfferStage.personalLinks)
        CatchSection(
          children: [
            for (final person in state.personal)
              CatchTextField(
                // No contract: the offer command checks the organizer's own
                // link, and no charge is started.
                key: ValueKey<String>('host-offer-link-${person.id}'),
                label: l10n.hostFormsOfferPaymentLink(
                  name: person.name ?? l10n.hostFormsAnonymous,
                ),
                mode: CatchTextFieldMode.web,
                value: person.link,
                onChanged: (value) => onPersonalLink(person.id, value),
              ),
          ],
        ),
      if (state.stage == HostOfferStage.review) _HostOfferReview(state: state),
      if (state.issued &&
          (state.stage == HostOfferStage.existing ||
              state.stage == HostOfferStage.review))
        CatchText(
          key: const ValueKey<String>('host-offer-issued'),
          l10n.hostEventOfferIssued,
          tone: CatchTextTone.secondary,
        ),
      if (state.stage == HostOfferStage.existing)
        CatchSection(
          title: l10n.hostFormsOfferExistingTitle,
          action: onRefreshOffers == null
              ? null
              : CatchSectionAction(
                  label: l10n.hostEventOfferRefresh,
                  onPressed: onRefreshOffers,
                ),
          children: [
            for (final offer in state.existing)
              CatchPersonRow(
                key: ValueKey<String>(
                  'host-offer-existing-${offer.item['offerId']}',
                ),
                name: offer.name ?? l10n.hostFormsAnonymous,
                value: hostOfferStatusText(l10n, offer.status),
                onTap: () => onOpenExisting(offer.item),
              ),
          ],
        ),
      if (state.stage == HostOfferStage.selected && selected != null) ...[
        if (state.canCloseExisting && onCloseExisting != null)
          CatchLinkRow(
            key: const ValueKey<String>('host-offer-close-existing'),
            title: l10n.hostFormsOfferExistingTitle,
            onTap: onCloseExisting,
          ),
        _HostOfferSelected(
          selected: selected,
          timezone: event?.timezone,
          preparing: state.progress == HostOfferProgress.message,
          bankChecked: bankChecked,
          reference: reference,
          note: manualNote,
          onPrepareMessage: onPrepareMessage,
          onOpenWhatsapp: onOpenWhatsapp,
          onCopyMessage: onCopyMessage,
          onSendRequest: onSendRequest,
          onReference: onReference,
          onManualNote: onManualNote,
          onBankChecked: onBankChecked,
          onAdmit: onAdmit,
        ),
      ],
      if (state.progress == HostOfferProgress.existing)
        CatchText(
          key: const ValueKey<String>('host-offer-progress'),
          l10n.hostEventOfferLoadingExisting,
          tone: CatchTextTone.secondary,
        ),
      if (state.failed || state.stale)
        CatchNotice.inline(
          body: state.stale
              ? l10n.hostFormsOfferStale
              : l10n.hostFormsOfferFailed,
          tone: CatchNoticeTone.danger,
          actions: [
            if (state.canRetry)
              CatchNoticeAction(
                label: l10n.sharedActionTryAgain,
                onPressed: onRetry,
              ),
          ],
        ),
    ]);
  }
}

/// The event an offer is for with the way to another one, or, until there
/// is one, the events to choose from and the way to a new one.
class HostOfferEventPicker extends StatelessWidget {
  const HostOfferEventPicker({
    super.key,
    required this.events,
    required this.onChoose,
    this.onChange,
    this.onCreate,
    this.creating = false,
    this.createError,
    this.more,
  });

  final List<HostOfferEvent> events;

  /// Null once the event is chosen: it is then only there to read.
  final ValueChanged<HostOfferEvent>? onChoose;

  /// Clears the chosen event; null while there is none to clear.
  final VoidCallback? onChange;

  /// Makes a new event; null hides it.
  final VoidCallback? onCreate;
  final bool creating;

  /// Why the last try to make one went nowhere.
  final Object? createError;

  /// Brings more events; null once all are listed.
  final CatchSectionMore? more;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostFormsOfferWhichEvent,
      action: onChange == null
          ? null
          : CatchSectionAction(
              label: l10n.hostEventOfferChangeEvent,
              onPressed: onChange,
            ),
      more: more,
      children: [
        for (final event in events)
          CatchEventRow(
            key: ValueKey<String>('host-offer-event-${event.id}'),
            title: event.name?.trim().isNotEmpty ?? false
                ? event.name!.trim()
                : l10n.hostFormsOfferUntitledEvent,
            date: hostEventDate(event.startsAt, event.timezone),
            support: hostOfferTime(event.startsAt, timezone: event.timezone),
            onTap: onChoose == null ? null : () => onChoose!(event),
          ),
        if (createError case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        if (onCreate case final create?)
          CatchLinkRow(
            key: const ValueKey<String>('host-offer-create-event'),
            title: l10n.hostsHostEventsListLabelNewEvent,
            busy: creating,
            onTap: create,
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
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n.hostFormsOfferWhoGetsIt,
          children: [
            for (final name in state.recipients) CatchPersonRow(name: name),
          ],
        ),
        CatchSection(
          children: [
            if (expiresAt != null)
              CatchText(
                l10n.hostFormsOfferHeldUntil(
                  when: hostOfferTime(
                    expiresAt,
                    timezone: state.event?.timezone,
                  ),
                ),
              ),
            CatchText(
              amount == null
                  ? l10n.hostFormsOfferCostUnknown
                  : l10n.hostFormsOfferCost(amount: amount),
            ),
            CatchText(
              key: const ValueKey<String>('host-offer-no-reservation'),
              l10n.hostEventOfferNoReservation,
            ),
          ],
        ),
        if (state.sent)
          CatchNotice.inline(
            body: l10n.hostFormsOfferSent,
            tone: CatchNoticeTone.success,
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
    required this.timezone,
    required this.preparing,
    required this.bankChecked,
    required this.reference,
    required this.note,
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

  /// The event's own time zone.
  final String? timezone;

  /// The WhatsApp message is being written.
  final bool preparing;
  final bool bankChecked;
  final String reference;
  final String note;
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
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          children: [
            CatchText(
              l10n.hostFormsOfferStatusLine(
                status: hostOfferStatusText(l10n, selected.status),
                when: hostOfferTime(selected.expiresAt, timezone: timezone),
              ),
            ),
            if (selected.signedInAt case final at?)
              CatchText(
                key: const ValueKey<String>('host-offer-signed-in'),
                l10n.hostFormsOfferSignedIn(
                  name: name,
                  when: hostOfferTime(at, timezone: timezone),
                ),
              ),
          ],
        ),
        if (selected.status == HostOfferStatus.offered)
          if (message != null)
            CatchMessagePreview(
              title: l10n.hostFormsOfferOnWhatsapp(name: name),
              note: l10n.hostEventOfferHandoffDisclosure,
              text: message,
              error: selected.openFailed && !selected.copied
                  ? l10n.hostFormsOfferWhatsappFailed
                  : null,
              actions: [
                CatchButton(
                  label: l10n.hostFormsOfferOpenWhatsapp,
                  fullWidth: true,
                  onPressed: selected.canOpenWhatsapp ? onOpenWhatsapp : null,
                ),
                CatchButton(
                  label: selected.copied
                      ? l10n.hostOnboardingDoneCopied
                      : l10n.hostFormsOfferCopyMessage,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: onCopyMessage,
                ),
              ],
            )
          else
            CatchSection(
              title: l10n.hostFormsOfferOnWhatsapp(name: name),
              children: [
                CatchText(
                  l10n.hostEventOfferHandoffDisclosure,
                  tone: CatchTextTone.secondary,
                ),
                if (selected.blocked)
                  CatchNotice.inline(
                    body: l10n.hostFormsOfferMessageBlocked,
                    tone: CatchNoticeTone.warning,
                  )
                else
                  CatchButton(
                    key: const ValueKey<String>('host-offer-prepare-message'),
                    label: l10n.hostFormsOfferPrepareMessage,
                    variant: CatchButtonVariant.secondary,
                    status: preparing
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: onPrepareMessage,
                  ),
              ],
            ),
        if (selected.paymentRequest case final request?)
          HostOfferRequestSection(
            name: name,
            view: request,
            onSend: onSendRequest,
          ),
        if (manual != null)
          _HostOfferManual(
            manual: manual,
            bankChecked: bankChecked,
            reference: reference,
            note: note,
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
    required this.reference,
    required this.note,
    required this.onReference,
    required this.onNote,
    required this.onBankChecked,
  });

  final HostOfferManual manual;
  final bool bankChecked;
  final String reference;
  final String note;
  final ValueChanged<String> onReference;
  final ValueChanged<String> onNote;
  final ValueChanged<bool> onBankChecked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n.hostFormsOfferPaymentTitle,
          children: [
            CatchText(
              l10n.hostFormsOfferPaymentKicker,
              tone: CatchTextTone.secondary,
            ),
            if (manual.status == HostManualPaymentStatus.evidenceSubmitted)
              CatchFactRow(
                label: l10n.hostFormsOfferPaymentReference,
                value: manual.reference,
              ),
            if (manual.status == HostManualPaymentStatus.hostAttestedReceived)
              CatchText(
                l10n.hostFormsOfferPaymentReceived,
                tone: CatchTextTone.success,
              ),
            if (manual.status == HostManualPaymentStatus.rejected)
              CatchText(
                l10n.hostFormsOfferPaymentRejected,
                tone: CatchTextTone.warning,
              ),
          ],
        ),
        if (manual.status == HostManualPaymentStatus.none)
          CatchFormScope(
            limits: _manualLimits,
            child: CatchTextField(
              key: const ValueKey<String>('host-offer-reference'),
              // No contract: a reference or a note, never a link or a token.
              field: _ManualField.text,
              label: l10n.hostFormsOfferPaymentReference,
              help: l10n.hostEventOfferNoReservation,
              value: reference,
              onChanged: onReference,
            ),
          ),
        if (manual.status == HostManualPaymentStatus.evidenceSubmitted) ...[
          CatchFormScope(
            limits: _manualLimits,
            child: CatchTextField(
              key: const ValueKey<String>('host-offer-review-note'),
              // No contract: a reference or a note, never a link or a token.
              field: _ManualField.text,
              label: l10n.hostFormsOfferPaymentNote,
              value: note,
              onChanged: onNote,
            ),
          ),
          CatchSettingRow(
            title: l10n.hostFormsOfferPaymentChecked,
            support: l10n.hostEventOfferNoReservation,
            value: bankChecked,
            contractExemption:
                'Explicit Host attestation after checking the bank receipt.',
            onChanged: onBankChecked,
          ),
        ],
      ],
    );
  }

  static const _manualLimits = <Object, CatchFieldLimits>{
    _ManualField.text: CatchFieldLimits(maxLength: hostOfferReferenceLimit),
  };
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
          CatchButton(
            key: const ValueKey<String>('host-offer-admit'),
            label: switch (admission.phase) {
              HostOfferAdmissionPhase.check =>
                l10n.hostFormsOfferLetInCheckAction,
              HostOfferAdmissionPhase.again =>
                l10n.hostFormsOfferLetInAgainAction,
              HostOfferAdmissionPhase.saved => l10n.sharedActionTryAgain,
              _ => l10n.hostFormsLetIn,
            },
            variant: CatchButtonVariant.secondary,
            status: admission.busy
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: onAdmit,
          ),
      ],
    );
  }
}

enum _ManualField { text }
