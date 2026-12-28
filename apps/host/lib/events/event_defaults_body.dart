import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Event defaults in the board's idiom: what every new event starts with,
/// as value rows, and how guests pay as a choice that saves on change.
/// Tickets, refunds, booking questions and messages save on change. A save
/// this phone could not confirm waits above them with Retry, and nothing
/// else changes until it goes through.
class HostEventDefaultsBody extends StatelessWidget {
  const HostEventDefaultsBody({
    super.key,
    required this.state,
    required this.onCollection,
    required this.onEdit,
    required this.onEditPolicy,
    required this.onRetry,
    this.onChange,
    this.onRetryUpdate,
    this.saving = false,
    this.venues,
    this.marketCurrency = defaultCurrencyCode,
  });

  final HostEventDefaultsState state;
  final ValueChanged<EventCollectionPreference> onCollection;

  /// Saves the defaults with one board setting changed.
  final ValueChanged<ManagerEventSetupPreferences>? onChange;

  /// Opens the editor for the text and number defaults.
  final VoidCallback onEdit;

  /// Opens the organizer's event policy: main activity, admission, ages and
  /// cancellation.
  final VoidCallback onEditPolicy;
  final VoidCallback onRetry;

  /// Sends again the save this phone could not confirm; null while there
  /// is none.
  final VoidCallback? onRetryUpdate;

  /// A defaults save is on its way.
  final bool saving;

  /// The organizer's saved places, to name the usual one; null until read.
  final List<OrganizerEventVenue>? venues;

  /// The currency of the organizer's market, from `organizerMarketCurrency`:
  /// the starting price is in it until the defaults name their own.
  final String marketCurrency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostEventDefaultsStatus.loading:
        return const CatchPageBody.screen(child: CatchLoadingIndicator());
      case HostEventDefaultsStatus.error:
        return CatchPageBody.screen(
          child: CatchErrorState(
            title: l10n.hostEventsDefaultsErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        );
      case HostEventDefaultsStatus.missing:
        return CatchPageBody.screen(
          child: CatchEmptyState(
            icon: CatchIcons.rules,
            title: l10n.hostEventsDefaultsPendingTitle,
            message: l10n.hostEventsDefaultsPendingBody,
          ),
        );
      case HostEventDefaultsStatus.ready:
        break;
    }
    final preferences = state.preferences!;
    final notSet = l10n.hostEventsDefaultsNotSet;
    final duration = preferences.usualDurationMinutes;
    final validity = preferences.offerValidityMinutes;
    final link = state.collectionMethods.paymentLink;
    final edit = CatchSectionAction(
      label: l10n.hostEventsDefaultsEdit,
      onPressed: onEdit,
    );
    final change = saving || onRetryUpdate != null ? null : onChange;
    // The starting price in whole units of the defaults' currency, by its
    // own exponent; the organizer's market currency stands in until one is
    // set.
    final currency = preferences.currency ?? marketCurrency;
    final factor = currencyDefinitionForCode(currency).minorUnitFactor;
    final symbol = NumberFormat.simpleCurrency(
      locale: Localizations.localeOf(context).toLanguageTag(),
      name: currency,
    ).currencySymbol;
    final priceWhole = (preferences.startingPriceMinor ?? 0) ~/ factor;
    final messages =
        preferences.autoMessages ??
        const EventAutoMessages(thankYou: false, arrival: false);
    final questions = preferences.askedAtBooking ?? const <String>[];
    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          if (onRetryUpdate case final retry?)
            CatchNotice.inline(
              key: const ValueKey<String>('event-defaults-unresolved'),
              tone: CatchNoticeTone.warning,
              title: l10n.hostsEventDefaultsPendingUpdate,
              body: l10n.hostsEventDefaultsPendingUpdateBody,
              action: CatchNoticeAction(
                label: l10n.hostsEventDefaultsRetryUpdate,
                onPressed: saving ? null : retry,
              ),
            ),
          CatchSection(
            title: context.l10n.hostEventSettingsTickets,
            children: [
              CatchIndexRow(
                title: context.l10n.hostEventSettingsStartingPrice,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchStepper(
                    key: const ValueKey<String>('host-event-defaults-price'),
                    value: priceWhole,
                    min: 0,
                    max: 1000000,
                    step: 50,
                    valueLabelBuilder: (value) => '$symbol${value.toInt()}',
                    decreaseSemanticLabel:
                        context.l10n.hostEventSettingsLowerPrice,
                    increaseSemanticLabel:
                        context.l10n.hostEventSettingsRaisePrice,
                    enabled: change != null,
                    onChanged: (value) => change?.call(
                      preferences.copyWith(
                        startingPriceMinor: value.toInt() * factor,
                      ),
                    ),
                  ),
                ),
              ),
              CatchIndexRow(
                title: context.l10n.hostEventSettingsPlaces,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchStepper(
                    key: const ValueKey<String>('host-event-defaults-places'),
                    value: preferences.places ?? 30,
                    min: 1,
                    max: 1000,
                    decreaseSemanticLabel:
                        context.l10n.hostEventSettingsFewerPlaces,
                    increaseSemanticLabel:
                        context.l10n.hostEventSettingsMorePlaces,
                    enabled: change != null,
                    onChanged: (value) => change?.call(
                      preferences.copyWith(places: value.toInt()),
                    ),
                  ),
                ),
              ),
              CatchIndexRow(
                title: context.l10n.hostEventSettingsWaitlistWhenFull,
                subtitle: context.l10n.hostEventSettingsWaitlistWhenFullBody,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('host-event-defaults-waitlist'),
                    value: preferences.waitlistEnabled ?? true,
                    semanticLabel:
                        context.l10n.hostEventSettingsWaitlistWhenFull,
                    contractExemption:
                        'An organizer default committed by its own command.',
                    onChanged: change == null
                        ? null
                        : (on) =>
                              change(preferences.copyWith(waitlistEnabled: on)),
                  ),
                ),
              ),
              CatchIndexRow(
                title: context.l10n.hostEventSettingsAskToJoin,
                subtitle: context.l10n.hostEventSettingsAskToJoinBody,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('host-event-defaults-ask'),
                    value: preferences.bookingMode == 'askFirst',
                    semanticLabel: context.l10n.hostEventSettingsAskToJoin,
                    contractExemption:
                        'An organizer default committed by its own command.',
                    onChanged: change == null
                        ? null
                        : (on) => change(
                            preferences.copyWith(
                              bookingMode: on ? 'askFirst' : 'anyone',
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                context.l10n.hostEventSettingsRefunds,
                variant: CatchTextVariant.sectionTitle,
              ),
              CatchText(
                context.l10n.hostEventSettingsRefundsBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              for (final (policy, title, note) in [
                (
                  'flexible',
                  context.l10n.hostEventSettingsRefund24h,
                  context.l10n.hostEventSettingsRefund24hBody,
                ),
                (
                  'standard',
                  context.l10n.hostEventSettingsRefund3d,
                  context.l10n.hostEventSettingsRefund3dBody,
                ),
                (
                  'strict',
                  context.l10n.hostEventSettingsRefundNone,
                  context.l10n.hostEventSettingsRefundNoneBody,
                ),
              ])
                CatchChoiceTile(
                  key: ValueKey<String>('host-event-defaults-refund-$policy'),
                  variant: CatchChoiceTileVariant.row,
                  title: title,
                  subtitle: note,
                  selected: preferences.refundPolicy == policy,
                  contractExemption:
                      'An organizer default committed by its own command.',
                  onTap: change == null || preferences.refundPolicy == policy
                      ? null
                      : () =>
                            change(preferences.copyWith(refundPolicy: policy)),
                ),
            ],
          ),
          CatchSection(
            title: context.l10n.hostEventSettingsAskedAtBooking,
            children: [
              CatchIndexRow(
                title: context.l10n.hostEventSettingsAskedAtBooking,
                end: CatchRowEnd.value(
                  questions.isEmpty
                      ? notSet
                      : context.l10n.hostEventSettingsAskedAtBookingCount(
                          count: questions.length,
                        ),
                ),
                onTap: null,
              ),
            ],
          ),
          CatchSection(
            title: context.l10n.hostEventSettingsMessages,
            children: [
              CatchIndexRow(
                title: context.l10n.hostEventSettingsThankYou,
                subtitle: context.l10n.hostEventSettingsThankYouBody,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('host-event-defaults-thanks'),
                    value: messages.thankYou,
                    semanticLabel: context.l10n.hostEventSettingsThankYou,
                    contractExemption:
                        'An organizer default committed by its own command.',
                    onChanged: change == null
                        ? null
                        : (on) => change(
                            preferences.copyWith(
                              autoMessages: EventAutoMessages(
                                thankYou: on,
                                arrival: messages.arrival,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              CatchIndexRow(
                title: context.l10n.hostEventSettingsArrival,
                subtitle: context.l10n.hostEventSettingsArrivalBody,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('host-event-defaults-arrival'),
                    value: messages.arrival,
                    semanticLabel: context.l10n.hostEventSettingsArrival,
                    contractExemption:
                        'An organizer default committed by its own command.',
                    onChanged: change == null
                        ? null
                        : (on) => change(
                            preferences.copyWith(
                              autoMessages: EventAutoMessages(
                                thankYou: messages.thankYou,
                                arrival: on,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostEventsDefaultsEachEvent,
            action: edit,
            children: [
              CatchIndexRow(
                title: l10n.hostEventsDefaultsLength,
                subtitle: l10n.hostEventsDefaultsLengthBody,
                end: CatchRowEnd.value(
                  duration == null
                      ? notSet
                      : EventFormatters.durationMinutes(duration),
                ),
                onTap: onEdit,
              ),
              CatchIndexRow(
                title: l10n.hostEventsDefaultsTimezone,
                end: CatchRowEnd.value(preferences.timezone ?? notSet),
                onTap: onEdit,
              ),
              CatchIndexRow(
                title: l10n.hostEventsDefaultsVenue,
                end: CatchRowEnd.value(
                  preferences.preferredVenueId == null
                      ? notSet
                      : usualVenue(
                              venues,
                              preferences.preferredVenueId,
                            )?.label ??
                            l10n.hostEventsDefaultsVenueSet,
                ),
                onTap: onEdit,
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostEventsDefaultsOffers,
            action: edit,
            children: [
              CatchIndexRow(
                title: l10n.hostEventsDefaultsOfferHolds,
                subtitle: l10n.hostEventsDefaultsOfferHoldsBody,
                end: CatchRowEnd.value(
                  validity == null
                      ? notSet
                      : EventFormatters.durationMinutes(validity),
                ),
                onTap: onEdit,
              ),
              CatchIndexRow(
                title: l10n.hostEventsDefaultsOfferMessage,
                subtitle: preferences.offerMessageTemplate ?? notSet,
                onTap: onEdit,
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.hostEventsDefaultsHowGuestsPay,
                variant: CatchTextVariant.sectionTitle,
              ),
              CatchText(
                l10n.hostEventsDefaultsHowGuestsPayBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              for (final option in EventCollectionPreference.values)
                CatchChoiceTile(
                  key: ValueKey<String>('host-event-defaults-${option.name}'),
                  variant: CatchChoiceTileVariant.row,
                  title: _collectionTitle(context, option),
                  subtitle: _collectionBody(context, option),
                  selected: preferences.collectionPreference == option,
                  contractExemption:
                      'An organizer default committed by its own command.',
                  onTap:
                      saving ||
                          onRetryUpdate != null ||
                          preferences.collectionPreference == option
                      ? null
                      : () => onCollection(option),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostEventsDefaultsPayments,
            action: edit,
            children: [
              CatchIndexRow(
                title: l10n.hostEventsDefaultsCurrency,
                end: CatchRowEnd.value(preferences.currency ?? notSet),
                onTap: onEdit,
              ),
              CatchIndexRow(
                title: l10n.hostEventsDefaultsInstructions,
                subtitle: preferences.paymentInstructions ?? notSet,
                onTap: onEdit,
                end: const CatchRowEnd.opens(),
              ),
              CatchIndexRow(
                title: l10n.hostEventsDefaultsPaymentLink,
                subtitle: (link.enabled ? link.url : null) ?? notSet,
                onTap: onEdit,
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
          CatchSection(
            key: const ValueKey<String>('host-event-defaults-policy'),
            title: l10n.hostsEventDefaultsBasics,
            children: [
              CatchIndexRow(
                title: l10n.hostsHostOrganizerProfileTitleDefaultActivity,
                onTap: onEditPolicy,
                end: const CatchRowEnd.opens(),
              ),
              CatchIndexRow(
                title: l10n.hostsHostOrganizerProfileTitleAdmission,
                onTap: onEditPolicy,
                end: const CatchRowEnd.opens(),
              ),
              CatchIndexRow(
                title: l10n.hostsHostOrganizerProfileTitleAgeRange,
                onTap: onEditPolicy,
                end: const CatchRowEnd.opens(),
              ),
              CatchIndexRow(
                title: l10n.hostsHostOrganizerProfileTitleCancellationPolicy,
                onTap: onEditPolicy,
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _collectionTitle(
  BuildContext context,
  EventCollectionPreference option,
) {
  final l10n = context.l10n;
  return switch (option) {
    EventCollectionPreference.catchCheckout => l10n.hostEventsDefaultsCheckout,
    EventCollectionPreference.reusablePage => l10n.hostEventsDefaultsPage,
    EventCollectionPreference.personalRequest => l10n.hostEventsDefaultsRequest,
    EventCollectionPreference.manualInstructions =>
      l10n.hostEventsDefaultsManual,
  };
}

String _collectionBody(BuildContext context, EventCollectionPreference option) {
  final l10n = context.l10n;
  return switch (option) {
    EventCollectionPreference.catchCheckout =>
      l10n.hostEventsDefaultsCheckoutBody,
    EventCollectionPreference.reusablePage => l10n.hostEventsDefaultsPageBody,
    EventCollectionPreference.personalRequest =>
      l10n.hostEventsDefaultsRequestBody,
    EventCollectionPreference.manualInstructions =>
      l10n.hostEventsDefaultsManualBody,
  };
}
