import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart'
    show EventAdmissionFormat, EventPrivateAccessMode;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:material_ui/material_ui.dart';

/// Website registration for one event: whether guests can book on the
/// organiser's web page, and the switch that turns it on or off.

/// Whether an event in [currency] can open standalone registration.
///
/// The payments catalog decides: registration opens where a provider serves
/// the currency's market (India, Nepal, Australia and the United States
/// today), and stays closed for a currency with no market or no provider,
/// such as GBP. The website projects a paid event on the same answer, and
/// the server still turns paid mode on only once it can prepare a payment
/// route for the organizer.
bool standaloneRegistrationCurrency(String currency) =>
    opensOrganizerCheckout(currency);

class HostPublicRegistrationField extends StatelessWidget {
  const HostPublicRegistrationField({
    super.key,
    required this.organizer,
    required this.event,
    required this.mutation,
    required this.onChanged,
  });

  final Organizer organizer;
  final Event event;
  final MutationState<dynamic> mutation;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final organizerPublished =
        organizer.appVisibility == OrganizerAppVisibility.discoverable &&
        organizer.publicPage?.allowsPublicWebRead == true;
    final policy = event.effectiveEventPolicy;
    final supportsStandaloneRegistration =
        standaloneRegistrationCurrency(event.currency) &&
        policy.basePriceInPaise == event.priceInPaise &&
        (event.priceInPaise == 0 ||
            event.priceInPaise >= 100 && event.priceInPaise <= 100000000) &&
        policy.pricingPolicy.cohortAdjustments.isEmpty &&
        policy.pricingPolicy.demandPricingRules.isEmpty &&
        policy.admissionPolicy.privateAccessPolicy.mode ==
            EventPrivateAccessMode.none &&
        policy.admissionPolicy.cohortCapacityLimits.isEmpty &&
        policy.admissionPolicy.balancedRatioPolicy == null &&
        !policy.admissionPolicy.crossPathsPairInventory.enabled &&
        event.constraints.maxMen == null &&
        event.constraints.maxWomen == null &&
        event.crossPathsPairHeldCount == 0 &&
        event.crossPathsPairConfirmedCount == 0 &&
        event.crossPathsPairHeldCohortCounts.values.every(
          (count) => count == 0,
        ) &&
        policy.admissionPolicy.format == EventAdmissionFormat.open &&
        !policy.admissionPolicy.inviteRequired &&
        !policy.admissionPolicy.membershipRequired &&
        !policy.admissionPolicy.manualApprovalRequired;
    final enabled =
        event.publicRegistrationEnabled &&
        event.publicRegistrationMode != EventPublicRegistrationMode.closed;
    final l10n = context.l10n;
    return CatchSection(
      key: const ValueKey<String>('host_event_website_registration_field'),
      footer: CatchStack(
        children: [
          CatchText(
            !supportsStandaloneRegistration
                ? l10n.hostsHostPublicRegistrationBodyUnsupported
                : !organizerPublished
                ? l10n.hostsHostPublicRegistrationBodyNeedsPage
                : event.priceInPaise > 0
                ? l10n.hostsHostPublicRegistrationBodyPaid
                : l10n.hostsHostPublicRegistrationBodyPublished,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          if (failedMutationError(mutation) case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          CatchButton(
            label: enabled
                ? l10n.hostsHostPublicRegistrationActionDisable
                : event.priceInPaise > 0
                ? l10n.hostsHostPublicRegistrationActionEnablePaid
                : l10n.hostsHostPublicRegistrationActionEnable,
            onPressed:
                (!organizerPublished || !supportsStandaloneRegistration) &&
                    !enabled
                ? null
                : () => onChanged(!enabled),
            status: mutation.isPending
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            variant: enabled
                ? CatchButtonVariant.secondary
                : CatchButtonVariant.primary,
            fullWidth: true,
          ),
        ],
      ),
      children: [
        CatchFactRow(
          label: l10n.hostsHostPublicRegistrationTitle,
          value: enabled
              ? l10n.hostsHostPublicRegistrationStatusOpen
              : l10n.hostsHostPublicRegistrationStatusOff,
        ),
      ],
    );
  }
}
