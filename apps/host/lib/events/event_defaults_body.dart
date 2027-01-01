import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/events/event_defaults_changes.dart';
import 'package:catch_host_app/events/event_defaults_pending_notice.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/events/offer_validity_text.dart';
import 'package:catch_host_app/events/widgets/event_defaults_field.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/time_zone_field.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_zone_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What every new event starts with, on one page: tickets, then each event's
/// length, time zone and place, who can come, refunds and offers.
/// Everything saves on change, and text when its field is left. How guests pay
/// is on Getting paid.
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
    this.saveError,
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

  /// The save the notice offers is on its way.
  final bool saving;

  /// Why the last save did not go through.
  final Object? saveError;

  /// The organizer's saved places, to name the usual one; null until read.
  final List<OrganizerEventVenue>? venues;

  /// The currency of the organizer's market, from `organizerMarketCurrency`:
  /// the starting price is in it until the defaults name their own.
  final String marketCurrency;

  /// The time zone of the organizer's market, from `organizerMarketTimeZone`:
  /// the place an empty time zone shows.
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
    return CatchDataBody<ManagerEventSetupPreferences>(
      data: switch (state.status) {
        HostEventDefaultsStatus.loading => const CatchData.loading(),
        HostEventDefaultsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostEventsDefaultsErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        ),
        HostEventDefaultsStatus.missing => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.settings,
            title: l10n.hostEventsDefaultsPendingTitle,
            message: l10n.hostEventsDefaultsPendingBody,
            actions: [
              CatchButton(
                key: const ValueKey<String>('event-defaults-check-again'),
                label: l10n.hostEventsRetry,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
        HostEventDefaultsStatus.ready => CatchData.ready(state.preferences!),
      },
      sample: const ManagerEventSetupPreferences(),
      lane: CatchPageBodySize.reading,
      sectionsBuilder: (preferences) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final duration = preferences.usualDurationMinutes;
        final validity = preferences.offerValidityMinutes;
        final change = onRetryUpdate == null ? onChange : null;
        // The starting price is in the defaults' currency; the organizer's market
        // currency stands in until one is set.
        final currency = preferences.currency ?? marketCurrency;
        final refunds = preferences.refundPolicy ?? fallbackRefund;
        final venueId = preferences.preferredVenueId;
        final places = venues ?? const <OrganizerEventVenue>[];
        final venue = usualVenue(venues, venueId);
        final noPlace = places.isEmpty && venueId == null;
        return [
          if (onRetryUpdate case final retry?)
            HostEventDefaultsPendingNotice(
              key: const ValueKey<String>('event-defaults-unresolved'),
              onRetry: retry,
              sending: saving,
              error: saveError,
            )
          else if (saveError case final error?)
            CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('event-defaults-save-error'),
              context: AppErrorContext.organizer,
            ),
          CatchMeter(
            key: const ValueKey<String>('event-defaults-set'),
            value: HostEventDefault.countSet(preferences),
            max: HostEventDefault.values.length,
            label: l10n.hostEventsDefaultsSet(
              count: HostEventDefault.countSet(preferences),
              total: HostEventDefault.values.length,
            ),
            showLabel: true,
          ),
          CatchSection(
            title: l10n.hostEventSettingsTickets,
            dividers: CatchSectionPlacement.none,
            children: [
              HostEventDefaultPriceField(
                key: const ValueKey<String>('host-event-defaults-price'),
                preferences: preferences,
                currency: currency,
                help: canPrice ? null : l10n.hostEventDefaultsPriceLocked,
                onChange: canPrice ? change : null,
              ),
              HostEventDefaultPlacesField(
                key: const ValueKey<String>('host-event-defaults-places'),
                preferences: preferences,
                onChange: change,
              ),
            ],
          ),
          CatchSection(
            children: [
              CatchSettingRow(
                key: const ValueKey<String>('host-event-defaults-waitlist'),
                title: l10n.hostEventSettingsWaitlistWhenFull,
                support: l10n.hostEventSettingsWaitlistWhenFullBody,
                value: preferences.waitlistEnabled ?? true,
                contractExemption:
                    'An organizer default committed by its own command.',
                onChanged: change == null
                    ? null
                    : (on) => change(preferences.copyWith(waitlistEnabled: on)),
              ),
              CatchSettingRow(
                key: const ValueKey<String>('host-event-defaults-ask'),
                title: l10n.hostEventSettingsAskToJoin,
                support: l10n.hostEventSettingsAskToJoinBody,
                value: preferences.bookingMode == 'askFirst',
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
            ],
          ),
          CatchFormScope(
            // Nothing here must be filled in, so no field says it is optional.
            limits: const {},
            child: CatchSection(
              title: l10n.hostEventsDefaultsEachEvent,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchChoiceField<int>(
                  key: const ValueKey<String>('event-defaults-duration'),
                  label: l10n.hostsEventDefaultsUsualDuration,
                  placeholder: l10n.hostsEventDefaultsChooseEachEvent,
                  optional: true,
                  value: duration,
                  options: [
                    for (final minutes in {...durationChoices, ?duration})
                      CatchSelectionMenuItem(
                        value: minutes,
                        label: EventFormatters.durationMinutes(minutes),
                      ),
                  ],
                  onChanged: change == null
                      ? null
                      : (minutes) => change(
                          preferences.copyWith(usualDurationMinutes: minutes),
                        ),
                ),
                TimeZoneField(
                  key: const ValueKey<String>('event-defaults-timezone'),
                  label: l10n.hostsPrivateEventTimezone,
                  optional: true,
                  value: preferences.timezone,
                  placeholder: timeZonePlace(marketTimeZone),
                  on: today,
                  onChanged: change == null
                      ? null
                      : (zone) => change(preferences.copyWith(timezone: zone)),
                ),
                CatchChoiceField<String>(
                  key: const ValueKey<String>('event-defaults-venue'),
                  label: l10n.hostEventsDefaultsVenue,
                  placeholder: l10n.hostsEventDefaultsChooseEachEvent,
                  help: noPlace && venues != null
                      ? l10n.hostEventsDefaultsVenueNone
                      : null,
                  optional: true,
                  value: venueId,
                  options: [
                    for (final place in places)
                      CatchSelectionMenuItem(
                        value: place.venueId,
                        label: place.label,
                      ),
                    // A place since removed can still be taken out.
                    if (venue == null && venueId != null)
                      CatchSelectionMenuItem(
                        value: venueId,
                        label: l10n.hostEventsDefaultsVenueSet,
                      ),
                  ],
                  onChanged: change == null || noPlace
                      ? null
                      : (id) =>
                            change(preferences.copyWith(preferredVenueId: id)),
                ),
              ],
            ),
          ),
          if (state.status == HostEventDefaultsStatus.ready) ?policy,
          CatchSection(
            title: l10n.hostEventSettingsRefunds,
            footer: CatchText(
              l10n.hostEventSettingsRefundsBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            children: [
              for (final (choice, title, note) in [
                (
                  'flexible',
                  l10n.hostEventSettingsRefund24h,
                  l10n.hostEventSettingsRefund24hBody,
                ),
                (
                  'standard',
                  l10n.hostEventSettingsRefund3d,
                  l10n.hostEventSettingsRefund3dBody,
                ),
                (
                  'strict',
                  l10n.hostEventSettingsRefundNone,
                  l10n.hostEventSettingsRefundNoneBody,
                ),
              ])
                CatchChoiceRow(
                  key: ValueKey<String>('host-event-defaults-refund-$choice'),
                  title: title,
                  support: note,
                  selected: refunds == choice,
                  contractExemption:
                      'An organizer default committed by its own command.',
                  onTap: change == null
                      ? null
                      : () {
                          if (refunds == choice) return;
                          change(preferences.copyWith(refundPolicy: choice));
                        },
                ),
            ],
          ),
          CatchFormScope(
            // Nothing here must be filled in, so no field says it is optional.
            limits: const {},
            child: CatchSection(
              title: l10n.hostEventsDefaultsOffers,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchChoiceField<int>(
                  key: const ValueKey<String>('event-defaults-offer-validity'),
                  label: l10n.hostsEventDefaultsOfferValidity,
                  placeholder: l10n.hostsEventDefaultsChooseEachEvent,
                  optional: true,
                  value: validity,
                  options: [
                    for (final minutes in {...validityChoices, ?validity})
                      CatchSelectionMenuItem(
                        value: minutes,
                        label: hostOfferValidityText(l10n, minutes),
                      ),
                  ],
                  onChanged: change == null
                      ? null
                      : (minutes) => change(
                          preferences.copyWith(offerValidityMinutes: minutes),
                        ),
                ),
                HostEventDefaultMessageField(
                  key: const ValueKey<String>('event-defaults-offer-message'),
                  preferences: preferences,
                  onChange: change,
                ),
              ],
            ),
          ),
        ];
      },
    );
  }
}
