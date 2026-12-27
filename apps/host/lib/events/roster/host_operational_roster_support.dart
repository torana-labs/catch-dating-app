part of 'host_operational_roster_section.dart';

String? _nullableText(String value) {
  final normalized = value.trim();
  return normalized.isEmpty ? null : normalized;
}

String _newImportKey() =>
    'host-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

String _newAttendanceOperationId(String attendeeId) =>
    'attendance_${attendeeId.hashCode.abs().toRadixString(36)}_'
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

String _newProviderSyncOperationId() =>
    'provider_sync_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

String _attendeeMeta(BuildContext context, EventAttendee attendee) => [
  _sourceCopy(context, attendee.source),
  attendee.phoneE164,
  attendee.email,
].whereType<String>().join(' · ');

String _sourceCopy(BuildContext context, EventAttendeeSource source) =>
    switch (source) {
      EventAttendeeSource.catchBooking =>
        context.l10n.hostsOperationalRosterSourceCatchBooking,
      EventAttendeeSource.hostImport =>
        context.l10n.hostsOperationalRosterSourceHostImport,
      EventAttendeeSource.hostManual =>
        context.l10n.hostsOperationalRosterSourceHostManual,
      EventAttendeeSource.webOtp =>
        context.l10n.hostsOperationalRosterSourceWebOtp,
      EventAttendeeSource.providerSync =>
        context.l10n.hostsOperationalRosterSourceProviderSync,
    };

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

String _statusCopy(BuildContext context, EventAttendeeStatus status) =>
    switch (status) {
      EventAttendeeStatus.invited =>
        context.l10n.hostsOperationalRosterStatusInvited,
      EventAttendeeStatus.registered =>
        context.l10n.hostsOperationalRosterStatusRegistered,
      EventAttendeeStatus.waitlisted =>
        context.l10n.hostsOperationalRosterStatusWaitlisted,
      EventAttendeeStatus.checkedIn =>
        context.l10n.hostsOperationalRosterStatusCheckedIn,
      EventAttendeeStatus.cancelled =>
        context.l10n.hostsOperationalRosterStatusRegistered,
    };
