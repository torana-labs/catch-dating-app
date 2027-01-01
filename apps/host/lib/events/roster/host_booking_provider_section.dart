import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The booking site of this event: what it can bring in, whether it is
/// connected, and how to connect, update or disconnect it. A spreadsheet from
/// that site goes in with the list above it.
class HostBookingProviderSection extends StatelessWidget {
  const HostBookingProviderSection({
    super.key,
    required this.value,
    required this.provider,
    required this.busy,
    required this.error,
    required this.onRetry,
    required this.onConnect,
    required this.onSync,
    required this.onDisconnect,
  });

  final AsyncValue<HostProviderSetup> value;
  final ExternalBookingProvider provider;
  final HostGuestIntakeAction? busy;

  /// Why connecting, updating or disconnecting failed.
  final Object? error;
  final VoidCallback onRetry;
  final VoidCallback onConnect;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = l10n.hostsOperationalRosterProviderTitle;
    return CatchAsyncBoundary<HostProviderSetup>(
      value: value,
      errorContext: AppErrorContext.event,
      onRetry: onRetry,
      loadingBuilder: (_) => EventAssistanceLoadingSection(title: title),
      errorBuilder: (_, error, _, retry) => CatchSection(
        title: title,
        children: [
          CatchLocalizedErrorBanner(
            error,
            context: AppErrorContext.event,
            onRetry: retry,
          ),
        ],
      ),
      builder: (context, setup) {
        final entry = setup.catalogFor(provider);
        final mapping = setup.mapping;
        final connection = setup.mappedConnection;
        final connected =
            provider == ExternalBookingProvider.luma &&
                connection != null &&
                mapping?.status == 'active'
            ? connection
            : null;
        final reconnect =
            connected?.status == 'credentialRevoked' ||
            connected?.status == 'disconnected';
        final actions =
            <({String label, HostGuestIntakeAction action, VoidCallback run})>[
              if (connected != null) ...[
                if (reconnect)
                  (
                    label: l10n.hostsOperationalRosterProviderReconnect,
                    action: HostGuestIntakeAction.connecting,
                    run: onConnect,
                  )
                else
                  (
                    label: l10n.hostsOperationalRosterProviderSyncNow,
                    action: HostGuestIntakeAction.syncing,
                    run: onSync,
                  ),
                (
                  label: l10n.hostsOperationalRosterProviderDisconnect,
                  action: HostGuestIntakeAction.disconnecting,
                  run: onDisconnect,
                ),
              ] else if (provider == ExternalBookingProvider.luma &&
                  entry?.availability == HostProviderAvailability.available)
                (
                  label: l10n.hostsOperationalRosterProviderConnect,
                  action: HostGuestIntakeAction.connecting,
                  run: onConnect,
                ),
            ];
        return CatchSection(
          title: l10n.hostsOperationalRosterProviderTitle,
          note: provider == ExternalBookingProvider.generic
              ? null
              : l10n.hostsOperationalRosterProviderBody(
                  provider: hostBookingProviderText(l10n, provider),
                ),
          footer: actions.isEmpty && error == null
              ? null
              : CatchStack(
                  children: [
                    if (error case final error?)
                      CatchLocalizedErrorBanner(
                        error,
                        context: AppErrorContext.event,
                      ),
                    for (final (:label, :action, :run) in actions)
                      CatchButton(
                        label: label,
                        variant: action == HostGuestIntakeAction.disconnecting
                            ? CatchButtonVariant.quiet
                            : CatchButtonVariant.secondary,
                        fullWidth: true,
                        status: busy == action
                            ? CatchButtonStatus.loading
                            : CatchButtonStatus.idle,
                        onPressed: run,
                      ),
                  ],
                ),
          children: [
            if (entry == null)
              CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                body: l10n.hostsOperationalRosterProviderUnavailable,
              )
            else if (connected == null) ...[
              CatchFactRow(
                label: _providerAvailability(context, entry.availability),
                value: entry.requirement,
              ),
              if (entry.importSupport ==
                  HostProviderImportSupport.sampleRequired)
                CatchNotice.inline(
                  tone: CatchNoticeTone.warning,
                  body: l10n.hostsOperationalRosterAdapterSampleRequired,
                ),
            ] else ...[
              if (connected.status != 'active')
                CatchNotice.inline(
                  tone: CatchNoticeTone.warning,
                  body: _providerConnectionStatus(context, connected.status),
                ),
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderAccount,
                value: connected.externalAccountName,
              ),
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderLastSync,
                value: switch (mapping?.lastSuccessfulSyncAt) {
                  null => l10n.hostsOperationalRosterProviderNeverSynced,
                  final at => AppTimeFormatters.dateTime(at.toLocal()),
                },
              ),
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderCoverage,
                value: _providerCoverage(context, connected.capabilities),
              ),
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderLimits,
                value: l10n.hostsOperationalRosterProviderLumaLimits,
              ),
            ],
          ],
        );
      },
    );
  }
}

String _providerCoverage(
  BuildContext context,
  HostProviderCapabilities capabilities,
) {
  final values = <String>[
    if (capabilities.rosterIdentity)
      context.l10n.hostsOperationalRosterProviderCapabilityGuests,
    if (capabilities.registrationStatus)
      context.l10n.hostsOperationalRosterProviderCapabilityStatus,
    if (capabilities.providerCheckIn)
      context.l10n.hostsOperationalRosterProviderCapabilityCheckIn,
  ];
  return values.join(' · ');
}

String _providerAvailability(
  BuildContext context,
  HostProviderAvailability value,
) => switch (value) {
  HostProviderAvailability.available =>
    context.l10n.hostsOperationalRosterProviderAvailable,
  HostProviderAvailability.exportOnly =>
    context.l10n.hostsOperationalRosterProviderExportOnly,
  HostProviderAvailability.configurationRequired =>
    context.l10n.hostsOperationalRosterProviderConfigurationRequired,
  HostProviderAvailability.partnerAccessRequired =>
    context.l10n.hostsOperationalRosterProviderPartnerRequired,
  HostProviderAvailability.sampleRequired =>
    context.l10n.hostsOperationalRosterProviderSampleRequired,
  HostProviderAvailability.manualOnly =>
    context.l10n.hostsOperationalRosterProviderManualOnly,
};

String _providerConnectionStatus(BuildContext context, String value) =>
    switch (value) {
      'degraded' => context.l10n.hostsOperationalRosterProviderStatusDegraded,
      'credentialRevoked' =>
        context.l10n.hostsOperationalRosterProviderStatusReconnect,
      _ => context.l10n.hostsOperationalRosterProviderStatusDisconnected,
    };

/// The name of a booking site.
String hostBookingProviderText(
  AppLocalizations l10n,
  ExternalBookingProvider provider,
) => switch (provider) {
  ExternalBookingProvider.catchPlatform =>
    l10n.hostsEventDetailsStepExternalProviderCatch,
  ExternalBookingProvider.generic =>
    l10n.hostsEventDetailsStepExternalProviderOther,
  ExternalBookingProvider.luma =>
    l10n.hostsEventDetailsStepExternalProviderLuma,
  ExternalBookingProvider.eventbrite =>
    l10n.hostsEventDetailsStepExternalProviderEventbrite,
  ExternalBookingProvider.partiful =>
    l10n.hostsEventDetailsStepExternalProviderPartiful,
  ExternalBookingProvider.posh =>
    l10n.hostsEventDetailsStepExternalProviderPosh,
  ExternalBookingProvider.bookmyshow =>
    l10n.hostsEventDetailsStepExternalProviderBookMyShow,
  ExternalBookingProvider.district =>
    l10n.hostsEventDetailsStepExternalProviderDistrict,
  ExternalBookingProvider.sortmyscene =>
    l10n.hostsEventDetailsStepExternalProviderSortMyScene,
  ExternalBookingProvider.airbnb =>
    l10n.hostsEventDetailsStepExternalProviderAirbnbExperiences,
};
