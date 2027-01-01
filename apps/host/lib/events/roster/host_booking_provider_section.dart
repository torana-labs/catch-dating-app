import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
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
    final state = catchAsyncStateFromAsyncValue(value);
    final setup = state.value;
    final entry = setup?.catalogFor(provider);
    final mapping = setup?.mapping;
    final connection = setup?.mappedConnection;
    final connected =
        provider == ExternalBookingProvider.luma &&
            connection != null &&
            mapping?.status == 'active'
        ? connection
        : null;
    final reconnect =
        connected?.status == 'credentialRevoked' ||
        connected?.status == 'disconnected';
    CatchButton button(
      String label,
      HostGuestIntakeAction action,
      VoidCallback onPressed, [
      CatchButtonVariant variant = CatchButtonVariant.primary,
    ]) => CatchButton(
      label: label,
      variant: variant,
      fullWidth: true,
      status: busy == action
          ? CatchButtonStatus.loading
          : CatchButtonStatus.idle,
      onPressed: onPressed,
    );
    final buttons = [
      if (connected != null) ...[
        if (reconnect)
          button(
            l10n.hostsOperationalRosterProviderReconnect,
            HostGuestIntakeAction.connecting,
            onConnect,
          )
        else
          button(
            l10n.hostsOperationalRosterProviderSyncNow,
            HostGuestIntakeAction.syncing,
            onSync,
          ),
        button(
          l10n.hostsOperationalRosterProviderDisconnect,
          HostGuestIntakeAction.disconnecting,
          onDisconnect,
          CatchButtonVariant.quiet,
        ),
      ] else if (provider == ExternalBookingProvider.luma &&
          entry?.availability == HostProviderAvailability.available)
        button(
          l10n.hostsOperationalRosterProviderConnect,
          HostGuestIntakeAction.connecting,
          onConnect,
        ),
    ];
    return CatchSection(
      title: l10n.hostsOperationalRosterProviderTitle,
      note: l10n.hostsOperationalRosterProviderBody(
        provider: hostBookingProviderText(l10n, provider),
      ),
      footer: buttons.isEmpty && error == null
          ? null
          : CatchStack(
              children: [
                if (error case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                ...buttons,
              ],
            ),
      children: [
        if (setup == null)
          if (state.error case final error?)
            CatchLocalizedErrorBanner(
              error,
              context: AppErrorContext.event,
              onRetry: onRetry,
            )
          else
            const CatchLoadingIndicator()
        else if (entry == null)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: l10n.hostsOperationalRosterProviderUnavailable,
          )
        else if (connected == null) ...[
          CatchFactRow(
            label: _providerAvailability(context, entry.availability),
            value: entry.requirement,
          ),
          if (entry.importSupport == HostProviderImportSupport.sampleRequired)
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
