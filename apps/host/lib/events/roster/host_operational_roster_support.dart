part of 'host_operational_roster_section.dart';

String? _nullableText(String value) {
  final normalized = value.trim();
  return normalized.isEmpty ? null : normalized;
}

String _newImportKey() =>
    'host-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

String _newProviderSyncOperationId() =>
    'provider_sync_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

String _providerDisplayName(
  BuildContext context,
  ExternalBookingProvider provider,
) => switch (provider) {
  ExternalBookingProvider.catchPlatform =>
    context.l10n.hostsEventDetailsStepExternalProviderCatch,
  ExternalBookingProvider.generic =>
    context.l10n.hostsEventDetailsStepExternalProviderOther,
  ExternalBookingProvider.luma =>
    context.l10n.hostsEventDetailsStepExternalProviderLuma,
  ExternalBookingProvider.eventbrite =>
    context.l10n.hostsEventDetailsStepExternalProviderEventbrite,
  ExternalBookingProvider.partiful =>
    context.l10n.hostsEventDetailsStepExternalProviderPartiful,
  ExternalBookingProvider.posh =>
    context.l10n.hostsEventDetailsStepExternalProviderPosh,
  ExternalBookingProvider.bookmyshow =>
    context.l10n.hostsEventDetailsStepExternalProviderBookMyShow,
  ExternalBookingProvider.district =>
    context.l10n.hostsEventDetailsStepExternalProviderDistrict,
  ExternalBookingProvider.sortmyscene =>
    context.l10n.hostsEventDetailsStepExternalProviderSortMyScene,
  ExternalBookingProvider.airbnb =>
    context.l10n.hostsEventDetailsStepExternalProviderAirbnbExperiences,
};
