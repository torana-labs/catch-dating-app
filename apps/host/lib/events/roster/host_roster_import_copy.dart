import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

String hostRosterFieldCopy(
  BuildContext context,
  HostRosterField field,
) => switch (field) {
  HostRosterField.displayName => context.l10n.hostsOperationalRosterFieldName,
  HostRosterField.phone => context.l10n.hostsOperationalRosterFieldPhone,
  HostRosterField.email => context.l10n.hostsOperationalRosterFieldEmail,
  HostRosterField.city => context.l10n.hostsOperationalRosterFieldCity,
  HostRosterField.externalReference =>
    context.l10n.hostsOperationalRosterFieldReference,
  HostRosterField.arrivalGroup =>
    context.l10n.hostsOperationalRosterFieldArrivalGroup,
  HostRosterField.ticketType => context.l10n.hostsOperationalRosterFieldTicket,
  HostRosterField.revenueAmount =>
    context.l10n.hostsOperationalRosterFieldRevenue,
  HostRosterField.revenueCurrency =>
    context.l10n.hostsOperationalRosterFieldCurrency,
  HostRosterField.status => context.l10n.hostsOperationalRosterFieldStatus,
};

String hostRosterImportIssueCopy(
  BuildContext context,
  HostRosterImportIssue issue,
) => switch (issue) {
  HostRosterImportIssue.unsupportedFile =>
    context.l10n.hostsOperationalRosterIssueUnsupported,
  HostRosterImportIssue.fileTooLarge =>
    context.l10n.hostsOperationalRosterIssueFileTooLarge,
  HostRosterImportIssue.expandedFileTooLarge =>
    context.l10n.hostsOperationalRosterIssueExpandedFileTooLarge,
  HostRosterImportIssue.missingRows =>
    context.l10n.hostsOperationalRosterIssueMissingRows,
  HostRosterImportIssue.tooManyColumns =>
    context.l10n.hostsOperationalRosterIssueTooManyColumns,
  HostRosterImportIssue.malformedCsv =>
    context.l10n.hostsOperationalRosterIssueMalformedCsv,
  HostRosterImportIssue.unreadableXlsx ||
  HostRosterImportIssue.missingWorksheet =>
    context.l10n.hostsOperationalRosterIssueUnreadableXlsx,
};
