import 'package:catch_bookings/bookings.dart';

enum HostRosterAdapterId {
  genericV1('generic-v1', 'Flexible spreadsheet'),
  lumaV1('luma-v1', 'Luma export'),
  eventbriteV1('eventbrite-v1', 'Eventbrite export'),
  partifulV1('partiful-v1', 'Partiful export'),
  poshV1('posh-v1', 'POSH export'),
  sampleRequired('sample-required', 'Format review needed');

  const HostRosterAdapterId(this.wireName, this.label);

  final String wireName;
  final String label;
}

enum HostRosterAdapterSupport { verified, generic, sampleRequired }

class HostRosterAdapterDetection {
  const HostRosterAdapterDetection({
    required this.adapterId,
    required this.support,
    required this.confidence,
    this.hintedAdapterId,
    this.providerMismatch = false,
  });

  final HostRosterAdapterId adapterId;
  final HostRosterAdapterSupport support;
  final double confidence;
  final HostRosterAdapterId? hintedAdapterId;
  final bool providerMismatch;
}

enum HostRosterField {
  displayName,
  phone,
  email,
  city,
  externalReference,
  arrivalGroup,
  ticketType,
  revenueAmount,
  revenueCurrency,
  status,
}

enum HostRosterImportIssue {
  unsupportedFile,
  fileTooLarge,
  expandedFileTooLarge,
  missingRows,
  tooManyColumns,
  malformedCsv,
  unreadableXlsx,
  missingWorksheet,
}

class HostRosterImportException implements Exception {
  const HostRosterImportException(this.issue, {this.cause});

  final HostRosterImportIssue issue;
  final Object? cause;

  @override
  String toString() => 'HostRosterImportException($issue, $cause)';
}

class HostRosterTable {
  const HostRosterTable({
    required this.fileName,
    required this.format,
    required this.headers,
    required this.rows,
    required this.suggestedMapping,
    required this.adapter,
    this.fileFingerprint = '',
    this.usedLegacyEncoding = false,
    this.worksheetCount = 1,
  });

  final String fileName;
  final EventAttendeeImportFormat format;
  final List<String> headers;
  final List<List<String>> rows;
  final Map<HostRosterField, int?> suggestedMapping;
  final HostRosterAdapterDetection adapter;
  final String fileFingerprint;
  final bool usedLegacyEncoding;
  final int worksheetCount;
}

List<String> uniqueHostRosterHeaders(List<String> rawHeaders) {
  final counts = <String, int>{};
  return [
    for (var index = 0; index < rawHeaders.length; index += 1)
      () {
        final base = rawHeaders[index].trim().isEmpty
            ? 'Column ${index + 1}'
            : rawHeaders[index].trim();
        final count = counts.update(
          base,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
        return count == 1 ? base : '$base ($count)';
      }(),
  ];
}

Map<HostRosterField, int?> suggestHostRosterMapping(
  List<String> headers, {
  HostRosterAdapterId adapterId = HostRosterAdapterId.genericV1,
}) {
  int? firstAlias(Set<String> aliases) {
    for (var index = 0; index < headers.length; index += 1) {
      final normalized = _normalizeHeader(headers[index]);
      if (aliases.contains(normalized)) return index;
    }
    return null;
  }

  return {
    HostRosterField.displayName: firstAlias({
      'name',
      'fullname',
      'guestname',
      'attendeename',
      'participantname',
      'ticketbuyer',
      'ticketbuyername',
      'buyername',
      'customername',
    }),
    HostRosterField.phone: firstAlias({
      'phone',
      'phonenumber',
      'mobile',
      'mobilenumber',
      'contactnumber',
      'whatsapp',
      'phonee164',
      'guestphone',
    }),
    HostRosterField.email: firstAlias({
      'email',
      'emailaddress',
      'guestemail',
      'attendeeemail',
    }),
    HostRosterField.city: firstAlias({
      'city',
      'guestcity',
      'attendeecity',
      'residencecity',
    }),
    HostRosterField.externalReference: firstAlias(
      _externalReferenceAliases(adapterId),
    ),
    HostRosterField.arrivalGroup: firstAlias(_arrivalGroupAliases(adapterId)),
    HostRosterField.ticketType: firstAlias({
      'ticket',
      'tickettype',
      'category',
      'pass',
      'ticketname',
    }),
    HostRosterField.revenueAmount: firstAlias({
      'amount',
      'amountpaid',
      'paidamount',
      'ordertotal',
      'ticketprice',
      'ticketamount',
      'revenue',
      'grossrevenue',
    }),
    HostRosterField.revenueCurrency: firstAlias({
      'currency',
      'currencycode',
      'paymentcurrency',
    }),
    HostRosterField.status: firstAlias({
      'status',
      'registrationstatus',
      'bookingstatus',
      'rsvpstatus',
      'approvalstatus',
      'attendeestatus',
      'checkinstatus',
    }),
  };
}

Set<String> _externalReferenceAliases(HostRosterAdapterId adapterId) =>
    switch (adapterId) {
      HostRosterAdapterId.eventbriteV1 || HostRosterAdapterId.poshV1 => {
        'attendeeid',
        'ticketid',
        'ticketkey',
        'id',
      },
      HostRosterAdapterId.lumaV1 => {'guestkey', 'guestid', 'attendeeid', 'id'},
      HostRosterAdapterId.genericV1 ||
      HostRosterAdapterId.partifulV1 ||
      HostRosterAdapterId.sampleRequired => {
        'id',
        'reference',
        'bookingid',
        'orderid',
        'ticketid',
        'guestkey',
        'ticketkey',
        'attendeeid',
        'order',
        'ordernumber',
      },
    };

Set<String> _arrivalGroupAliases(HostRosterAdapterId adapterId) {
  const common = {
    'arrivalgroup',
    'groupid',
    'partyid',
    'bookinggroup',
    'buyeremail',
    'ticketbuyeremail',
  };
  return switch (adapterId) {
    HostRosterAdapterId.eventbriteV1 || HostRosterAdapterId.poshV1 => {
      'orderid',
      'ordernumber',
      'order',
      'bookingid',
      ...common,
    },
    HostRosterAdapterId.genericV1 ||
    HostRosterAdapterId.lumaV1 ||
    HostRosterAdapterId.partifulV1 ||
    HostRosterAdapterId.sampleRequired => common,
  };
}

String _normalizeHeader(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

int? parseHostRosterRevenueAmountMinor(String value) {
  final normalized = value.trim().replaceAll(',', '');
  final match = RegExp(
    r'^(?:[^0-9-]*)?([0-9]+)(?:\.([0-9]{1,2}))?$',
  ).firstMatch(normalized);
  if (match == null) return null;
  final whole = int.tryParse(match.group(1)!);
  if (whole == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final minor = whole * 100 + (int.tryParse(fraction) ?? 0);
  return minor <= 9007199254740991 ? minor : null;
}
