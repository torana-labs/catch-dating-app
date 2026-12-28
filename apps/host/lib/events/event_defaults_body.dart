import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/organizer/tab_copy.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// What every new event starts with, on one page: tickets, then each event's
/// length, time zone and place, who can come, refunds, offers and messages.
/// Everything saves on change. How guests pay is on Getting paid.
///
/// A save this phone could not confirm waits above them with Retry, and
/// nothing else changes until it goes through.
class HostEventDefaultsBody extends StatelessWidget {
  const HostEventDefaultsBody({
    super.key,
    required this.state,
    required this.onRetry,
    this.onChange,
    this.onRetryUpdate,
    this.saving = false,
    this.venues,
    this.marketCurrency = defaultCurrencyCode,
    this.marketTimeZone = defaultTimeZone,
    this.canPrice = true,
    this.fallbackRefund,
    this.policy,
  });

  final HostEventDefaultsState state;

  /// Saves the defaults with one board setting changed.
  final ValueChanged<ManagerEventSetupPreferences>? onChange;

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

  /// The time zone of the organizer's market, from `organizerMarketTimeZone`:
  /// the example an empty time zone shows.
  final String marketTimeZone;

  /// Prices need the permission to change how the organizer gets paid, so a
  /// host without it reads the starting price.
  final bool canPrice;

  /// The refunds new events get while the organizer has not chosen here.
  final String? fallbackRefund;

  /// The main activity, admission and ages, which save on their own; null
  /// while the organizer can't be read.
  final Widget? policy;

  static const durationChoices = <int>[
    15,
    30,
    45,
    60,
    90,
    120,
    180,
    240,
    360,
    480,
    720,
    1440,
    2880,
    BusinessRules.eventMaxDurationMinutes,
  ];
  static const validityChoices = <int>[5, 15, 30, 60, 120, 1440, 2880, 10080];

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
    final duration = preferences.usualDurationMinutes;
    final validity = preferences.offerValidityMinutes;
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
    final refunds = preferences.refundPolicy ?? fallbackRefund;
    final copy = catchFieldCopy(l10n);
    final venueId = preferences.preferredVenueId;
    final places = venues ?? const <OrganizerEventVenue>[];
    final venue = usualVenue(venues, venueId);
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
                subtitle: canPrice ? null : l10n.hostEventDefaultsPriceLocked,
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
                    enabled: canPrice && change != null,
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
          CatchSection(
            title: l10n.hostEventsDefaultsEachEvent,
            children: [
              CatchField<int>.control(
                copy: copy,
                key: const ValueKey<String>('event-defaults-duration'),
                title: l10n.hostsEventDefaultsUsualDuration,
                contractExemption:
                    'Organizer event default saved by its command.',
                body: duration == null
                    ? l10n.hostsEventDefaultsChooseEachEvent
                    : EventFormatters.durationMinutes(duration),
                icon: CatchIcons.time,
                child: CatchChoiceInput<int>(
                  values: durationChoices,
                  itemLabelBuilder: EventFormatters.durationMinutes,
                  selected: duration == null ? const <int>{} : {duration},
                  mode: CatchChipMode.single,
                  autoClose: true,
                  onChanged: change == null
                      ? null
                      : (selection) {
                          if (selection.isEmpty) return;
                          change(
                            preferences.copyWith(
                              usualDurationMinutes: selection.single,
                            ),
                          );
                        },
                ),
              ),
              if (duration != null)
                CatchField.action(
                  copy: copy,
                  key: const ValueKey<String>('event-defaults-clear-duration'),
                  title: l10n.hostsEventDefaultsClearDuration,
                  body: l10n.hostsEventDefaultsChooseEachEvent,
                  onTap: change == null
                      ? null
                      : () => change(
                          preferences.copyWith(usualDurationMinutes: null),
                        ),
                ),
              CatchField.input(
                copy: copy,
                key: ValueKey<String>(
                  'event-defaults-timezone-${preferences.timezone}',
                ),
                title: l10n.hostsPrivateEventTimezone,
                contractExemption:
                    'Organizer event default saved by its command.',
                initialValue: preferences.timezone ?? '',
                inputHint: marketTimeZone,
                helperText: l10n.hostsEventDefaultsTimezoneHint,
                inputMode: _inputMode,
                maxLength: 100,
                onSubmitted: change == null
                    ? null
                    : (value) {
                        final trimmed = value.trim();
                        if (trimmed.length > 100) return;
                        change(
                          preferences.copyWith(
                            timezone: trimmed.isEmpty ? null : trimmed,
                          ),
                        );
                      },
              ),
              if (places.isEmpty)
                CatchField.read(
                  copy: copy,
                  title: l10n.hostEventsDefaultsVenue,
                  body: venueId == null && venues != null
                      ? l10n.hostEventsDefaultsVenueNone
                      : _venueValue(l10n, venue, venueId),
                  icon: CatchIcons.location,
                )
              else
                CatchField<String>.control(
                  copy: copy,
                  key: const ValueKey<String>('event-defaults-venue'),
                  title: l10n.hostEventsDefaultsVenue,
                  contractExemption:
                      'Organizer event default saved by its command.',
                  body: _venueValue(l10n, venue, venueId),
                  icon: CatchIcons.location,
                  child: CatchChoiceInput<String>(
                    values: [for (final place in places) place.venueId],
                    itemLabelBuilder: (id) => usualVenue(places, id)!.label,
                    selected: venue == null
                        ? const <String>{}
                        : {venue.venueId},
                    mode: CatchChipMode.single,
                    autoClose: true,
                    onChanged: change == null
                        ? null
                        : (selection) {
                            if (selection.isEmpty) return;
                            change(
                              preferences.copyWith(
                                preferredVenueId: selection.single,
                              ),
                            );
                          },
                  ),
                ),
              if (venueId != null)
                CatchField.action(
                  copy: copy,
                  key: const ValueKey<String>('event-defaults-clear-venue'),
                  title: l10n.hostsEventDefaultsClearVenue,
                  body: l10n.hostsEventDefaultsChooseEachEvent,
                  onTap: change == null
                      ? null
                      : () => change(
                          preferences.copyWith(preferredVenueId: null),
                        ),
                ),
            ],
          ),
          ?policy,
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
              for (final (choice, title, note) in [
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
                  key: ValueKey<String>('host-event-defaults-refund-$choice'),
                  variant: CatchChoiceTileVariant.row,
                  title: title,
                  subtitle: note,
                  selected: refunds == choice,
                  contractExemption:
                      'An organizer default committed by its own command.',
                  // The chosen one stays bright; only a locked list dims.
                  onTap: change == null
                      ? null
                      : () {
                          if (refunds == choice) return;
                          change(preferences.copyWith(refundPolicy: choice));
                        },
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostEventsDefaultsOffers,
            children: [
              CatchField<int>.control(
                copy: copy,
                key: const ValueKey<String>('event-defaults-offer-validity'),
                title: l10n.hostsEventDefaultsOfferValidity,
                contractExemption:
                    'Organizer event default saved by its command.',
                body: validity == null
                    ? l10n.hostsEventDefaultsChooseEachEvent
                    : _minutes(l10n, validity),
                icon: CatchIcons.time,
                child: CatchChoiceInput<int>(
                  values: validityChoices,
                  itemLabelBuilder: (value) => _minutes(l10n, value),
                  selected: validity == null ? const <int>{} : {validity},
                  mode: CatchChipMode.single,
                  autoClose: true,
                  onChanged: change == null
                      ? null
                      : (selection) {
                          if (selection.isEmpty) return;
                          change(
                            preferences.copyWith(
                              offerValidityMinutes: selection.single,
                            ),
                          );
                        },
                ),
              ),
              if (validity != null)
                CatchField.action(
                  copy: copy,
                  key: const ValueKey<String>('event-defaults-clear-validity'),
                  title: l10n.hostsEventDefaultsClearValidity,
                  body: l10n.hostsEventDefaultsChooseEachEvent,
                  onTap: change == null
                      ? null
                      : () => change(
                          preferences.copyWith(offerValidityMinutes: null),
                        ),
                ),
              CatchField.input(
                copy: copy,
                key: ValueKey<String>(
                  'event-defaults-offer-message-${preferences.offerMessageTemplate}',
                ),
                title: l10n.hostsEventDefaultsMessageTemplate,
                contractExemption:
                    'Organizer event default saved by its command.',
                initialValue: preferences.offerMessageTemplate ?? '',
                inputHint: l10n.hostsEventDefaultsMessageTemplateHint,
                inputMode: _inputMode,
                maxLines: 3,
                maxLength: 1000,
                onValidate: (value) => _tooLong(l10n, value),
                onSubmitted: change == null
                    ? null
                    : (value) {
                        final trimmed = value.trim();
                        if (trimmed.length > 1000) return;
                        change(
                          preferences.copyWith(
                            offerMessageTemplate: trimmed.isEmpty
                                ? null
                                : trimmed,
                          ),
                        );
                      },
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
        ],
      ),
    );
  }

  CatchTextInputMode get _inputMode =>
      onChange == null || saving || onRetryUpdate != null
      ? CatchTextInputMode.inactive
      : CatchTextInputMode.editable;

  static String _venueValue(
    AppLocalizations l10n,
    OrganizerEventVenue? venue,
    String? venueId,
  ) =>
      venue?.label ??
      (venueId == null
          ? l10n.hostsEventDefaultsChooseEachEvent
          : l10n.hostEventsDefaultsVenueSet);

  static String _minutes(AppLocalizations l10n, int value) =>
      l10n.hostsEventDefaultsMinutes(minutes: value);

  static String? _tooLong(AppLocalizations l10n, String? value) =>
      value != null && value.trim().length > 1000
      ? l10n.hostsEventDefaultsTextTooLong
      : null;
}
