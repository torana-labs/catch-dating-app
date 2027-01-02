import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The site an event's guests book on, and how its list comes in: the connected
/// calendar and when it was last read, or how to connect it.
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
  final Set<HostGuestIntakeAction> busy;

  /// Why connecting, updating or disconnecting failed.
  final Object? error;
  final VoidCallback onRetry;
  final VoidCallback onConnect;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final title = context.l10n.hostsOperationalRosterProviderTitle;
    return CatchAsyncBoundary<HostProviderSetup>(
      value: value,
      errorContext: AppErrorContext.event,
      onRetry: onRetry,
      loadingBuilder: (_) => CatchSection(
        title: title,
        more: CatchSectionMore(
          label: context.l10n.hostEventsStillLoading,
          status: CatchButtonStatus.loading,
          onPressed: () {},
        ),
        children: const [],
      ),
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
        final l10n = context.l10n;
        final problem = switch (error) {
          null => null,
          final error => CatchLocalizedErrorBanner(
            error,
            context: AppErrorContext.event,
          ),
        };
        final entry = setup.catalogFor(provider);
        if (entry == null) {
          return CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: l10n.hostsOperationalRosterProviderUnavailable,
          );
        }
        final mapping = setup.mapping;
        final connection = setup.mappedConnection;
        if (provider == ExternalBookingProvider.luma &&
            mapping != null &&
            connection != null &&
            mapping.status == 'active') {
          final reconnect =
              connection.status == 'credentialRevoked' ||
              connection.status == 'disconnected';
          final readAt = mapping.lastSuccessfulSyncAt;
          return CatchSection(
            title: l10n.hostsOperationalRosterProviderTitle,
            footer: CatchStack(
              children: [
                ?problem,
                CatchText(
                  l10n.hostsOperationalRosterProviderLumaLimits,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              ],
            ),
            children: [
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderAccount,
                value: connection.externalAccountName,
              ),
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderStatus,
                value: _providerConnectionStatus(context, connection.status),
              ),
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderCoverage,
                value: _providerCoverage(context, connection.capabilities),
              ),
              CatchFactRow(
                label: l10n.hostsOperationalRosterProviderLastSync,
                value: readAt == null
                    ? l10n.hostsOperationalRosterProviderNeverSynced
                    : AppTimeFormatters.dateTime(readAt.toLocal()),
              ),
              CatchLinkRow(
                key: const ValueKey<String>('host-booking-source-update'),
                title: reconnect
                    ? l10n.hostsOperationalRosterProviderReconnect
                    : l10n.hostsOperationalRosterProviderSyncNow,
                busy: busy.contains(
                  reconnect
                      ? HostGuestIntakeAction.connecting
                      : HostGuestIntakeAction.syncing,
                ),
                onTap: reconnect ? onConnect : onSync,
              ),
              CatchLinkRow(
                key: const ValueKey<String>('host-booking-source-disconnect'),
                title: l10n.hostsOperationalRosterProviderDisconnect,
                destructive: true,
                busy: busy.contains(HostGuestIntakeAction.disconnecting),
                onTap: onDisconnect,
              ),
            ],
          );
        }
        if (provider == ExternalBookingProvider.luma &&
            entry.availability == HostProviderAvailability.available) {
          return CatchSection(
            title: l10n.hostsOperationalRosterProviderTitle,
            footer: problem,
            children: [
              CatchLinkRow(
                key: const ValueKey<String>('host-booking-source-connect'),
                title: l10n.hostsOperationalRosterProviderConnect,
                support: entry.requirement,
                busy: busy.contains(HostGuestIntakeAction.connecting),
                onTap: onConnect,
              ),
            ],
          );
        }
        return CatchSection(
          title: l10n.hostsOperationalRosterProviderTitle,
          footer: CatchStack(
            children: [
              ?problem,
              CatchText(
                entry.importSupport == HostProviderImportSupport.sampleRequired
                    ? '${entry.requirement} '
                          '${l10n.hostsOperationalRosterAdapterSampleRequired}'
                    : entry.requirement,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          children: [
            CatchFactRow(
              label: entry.displayName,
              value: _providerAvailability(context, entry.availability),
            ),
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
      'active' => context.l10n.hostsOperationalRosterProviderStatusActive,
      'degraded' => context.l10n.hostsOperationalRosterProviderStatusDegraded,
      'credentialRevoked' =>
        context.l10n.hostsOperationalRosterProviderStatusReconnect,
      _ => context.l10n.hostsOperationalRosterProviderStatusDisconnected,
    };
