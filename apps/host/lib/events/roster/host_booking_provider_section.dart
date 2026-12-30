import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HostBookingProviderSection extends StatelessWidget {
  const HostBookingProviderSection({
    super.key,
    required this.value,
    required this.provider,
    required this.mutationPending,
    required this.allowChanges,
    required this.onRetry,
    required this.onConnect,
    required this.onSync,
    required this.onDisconnect,
    required this.onImport,
  });

  final AsyncValue<HostProviderSetup>? value;
  final ExternalBookingProvider provider;
  final bool mutationPending;
  final bool allowChanges;
  final VoidCallback onRetry;
  final VoidCallback onConnect;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final setupValue = value;
    if (setupValue == null) {
      return CatchText(
        context.l10n.hostsOperationalRosterProviderOpenToLoad,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      );
    }
    return CatchAsyncBoundary<HostProviderSetup>(
      value: setupValue,
      errorContext: AppErrorContext.event,
      onRetry: onRetry,
      loadingBuilder: (_) => const CatchSection.loading(rows: 1),
      errorBuilder: (context, _, _, onRetry) => CatchSection.failed(
        message: context.l10n.loadFailedTheConnection,
        retryLabel: context.l10n.sharedActionTryAgain,
        onRetry: onRetry,
      ),
      builder: (context, setup) {
        final entry = setup.catalogFor(provider);
        if (entry == null) {
          return CatchBanner.error(
            message: context.l10n.hostsOperationalRosterProviderUnavailable,
          );
        }
        final mapping = setup.mapping;
        final connection = setup.mappedConnection;
        if (provider == ExternalBookingProvider.luma &&
            mapping != null &&
            connection != null &&
            mapping.status == 'active') {
          final reconnectRequired =
              connection.status == 'credentialRevoked' ||
              connection.status == 'disconnected';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: CatchBadge.functional(
                  label: _providerConnectionStatus(context, connection.status),
                  tone: connection.status == 'active'
                      ? CatchBadgeTone.success
                      : CatchBadgeTone.warning,
                ),
              ),
              gapH8,
              CatchFieldLanes.divided(
                children: [
                  CatchField.read(
                    copy: catchFieldCopy(context.l10n),
                    title: context.l10n.hostsOperationalRosterProviderAccount,
                    body: connection.externalAccountName,
                    icon: CatchIcons.link,
                  ),
                  CatchField.read(
                    copy: catchFieldCopy(context.l10n),
                    title: context.l10n.hostsOperationalRosterProviderCoverage,
                    body: _providerCoverage(context, connection.capabilities),
                    icon: CatchIcons.people,
                  ),
                  CatchField.read(
                    copy: catchFieldCopy(context.l10n),
                    title: context.l10n.hostsOperationalRosterProviderLastSync,
                    body: mapping.lastSuccessfulSyncAt == null
                        ? context.l10n.hostsOperationalRosterProviderNeverSynced
                        : AppTimeFormatters.dateTime(
                            mapping.lastSuccessfulSyncAt!.toLocal(),
                          ),
                    icon: CatchIcons.refresh,
                  ),
                  CatchField.read(
                    copy: catchFieldCopy(context.l10n),
                    title: context.l10n.hostsOperationalRosterProviderLimits,
                    body: context.l10n.hostsOperationalRosterProviderLumaLimits,
                    icon: CatchIcons.info,
                  ),
                ],
              ),
              if (allowChanges) ...[
                gapH12,
                Wrap(
                  spacing: CatchSpacing.s2,
                  runSpacing: CatchSpacing.s2,
                  children: [
                    if (reconnectRequired)
                      CatchButton(
                        label: context
                            .l10n
                            .hostsOperationalRosterProviderReconnect,
                        onPressed: mutationPending ? null : onConnect,
                        status: (mutationPending)
                            ? CatchButtonStatus.loading
                            : CatchButtonStatus.idle,
                        size: CatchButtonSize.md,
                        leading: CatchIcon(CatchIcons.key),
                      )
                    else
                      CatchButton(
                        label:
                            context.l10n.hostsOperationalRosterProviderSyncNow,
                        onPressed: mutationPending ? null : onSync,
                        status: (mutationPending)
                            ? CatchButtonStatus.loading
                            : CatchButtonStatus.idle,
                        size: CatchButtonSize.md,
                        leading: CatchIcon(CatchIcons.sync),
                      ),
                    CatchButton(
                      label:
                          context.l10n.hostsOperationalRosterProviderDisconnect,
                      onPressed: mutationPending ? null : onDisconnect,
                      size: CatchButtonSize.md,
                      variant: CatchButtonVariant.quiet,
                    ),
                  ],
                ),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: CatchBadge.functional(
                label: _providerAvailability(context, entry.availability),
                tone: entry.availability == HostProviderAvailability.available
                    ? CatchBadgeTone.brand
                    : CatchBadgeTone.neutral,
              ),
            ),
            gapH8,
            CatchText(
              entry.requirement,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (entry.importSupport ==
                HostProviderImportSupport.sampleRequired) ...[
              gapH8,
              CatchBanner.error(
                message:
                    context.l10n.hostsOperationalRosterAdapterSampleRequired,
              ),
            ],
            if (allowChanges) ...[
              gapH12,
              Wrap(
                spacing: CatchSpacing.s2,
                runSpacing: CatchSpacing.s2,
                children: [
                  if (provider == ExternalBookingProvider.luma &&
                      entry.availability == HostProviderAvailability.available)
                    CatchButton(
                      label: context.l10n.hostsOperationalRosterProviderConnect,
                      onPressed: mutationPending ? null : onConnect,
                      status: (mutationPending)
                          ? CatchButtonStatus.loading
                          : CatchButtonStatus.idle,
                      size: CatchButtonSize.md,
                      leading: CatchIcon(CatchIcons.key),
                    ),
                  if (entry.capabilities.fileImport)
                    CatchButton(
                      label: context.l10n.hostsOperationalRosterProviderImport,
                      onPressed: mutationPending ? null : onImport,
                      size: CatchButtonSize.md,
                      variant: CatchButtonVariant.secondary,
                      leading: CatchIcon(CatchIcons.upload),
                    ),
                ],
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
      'active' => context.l10n.hostsOperationalRosterProviderStatusActive,
      'degraded' => context.l10n.hostsOperationalRosterProviderStatusDegraded,
      'credentialRevoked' =>
        context.l10n.hostsOperationalRosterProviderStatusReconnect,
      _ => context.l10n.hostsOperationalRosterProviderStatusDisconnected,
    };
