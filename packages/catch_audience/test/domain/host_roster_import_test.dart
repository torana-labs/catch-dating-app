import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:catch_audience/data/host_roster_file_parser.dart';
import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cells under the column the parser suggests for [field].
List<String> _column(HostRosterTable table, HostRosterField field) => [
  for (final row in table.rows) row[table.suggestedMapping[field]!],
];

List<String> _names(HostRosterTable table) =>
    _column(table, HostRosterField.displayName);

void main() {
  test('CSV parser maps common columns and quoted values', () {
    final table = parseHostRosterFile(
      fileName: 'guests.csv',
      bytes: Uint8List.fromList(
        utf8.encode(
          'Full Name,Mobile,Email,Ticket Type,Status\r\n'
          '"Shah, Asha",9876543210,asha@example.com,General,Confirmed\r\n'
          'Ravi Rao,+919812345678,ravi@example.com,VIP,Waitlisted',
        ),
      ),
    );

    expect(table.suggestedMapping[HostRosterField.displayName], 0);
    expect(table.suggestedMapping[HostRosterField.phone], 1);
    expect(table.adapter.adapterId, HostRosterAdapterId.genericV1);
    expect(table.suggestedMapping[HostRosterField.status], 4);
    expect(table.rows.map((row) => row[0]), ['Shah, Asha', 'Ravi Rao']);
  });

  test('a guest city column is recognized', () {
    expect(
      suggestHostRosterMapping(const [
        'Name',
        'Phone',
        'Guest City',
      ])[HostRosterField.city],
      2,
    );
  });

  test('Luma export is detected and maps provider-specific fields', () {
    final table = parseHostRosterFile(
      fileName: 'luma-guests.csv',
      bytes: Uint8List.fromList(
        utf8.encode(
          'Name,Email,Phone Number,Approval Status,Ticket Type,Guest Key,Registration Date\n'
          'Asha Shah,asha@example.com,+919876543210,Approved,General,guest_1,2026-08-11',
        ),
      ),
    );

    expect(table.adapter.adapterId, HostRosterAdapterId.lumaV1);
    expect(table.suggestedMapping[HostRosterField.externalReference], 5);
    expect(_names(table), ['Asha Shah']);
  });

  test('Eventbrite adapter combines first and last name columns', () {
    final table = parseHostRosterFile(
      fileName: 'eventbrite-attendees.csv',
      bytes: Uint8List.fromList(
        utf8.encode(
          'First Name,Last Name,Email,Order ID,Ticket Type,Attendee Status\n'
          'Asha,Shah,asha@example.com,12345,General,Attending',
        ),
      ),
    );

    expect(table.adapter.adapterId, HostRosterAdapterId.eventbriteV1);
    expect(table.headers.last, 'Guest name');
    expect(_names(table), ['Asha Shah']);
  });

  test('Eventbrite group tickets keep guest ids and shared arrival group', () {
    final table = parseHostRosterFile(
      fileName: 'eventbrite-group-tickets.csv',
      bytes: Uint8List.fromList(
        utf8.encode(
          'First Name,Last Name,Email,Order ID,Attendee ID,Ticket Type,Attendee Status\n'
          'Asha,Shah,buyer@example.com,order-7,attendee-7a,General,Attending\n'
          'Ravi,Rao,buyer@example.com,order-7,attendee-7b,General,Attending',
        ),
      ),
    );

    expect(_column(table, HostRosterField.externalReference), [
      'attendee-7a',
      'attendee-7b',
    ]);
    expect(_column(table, HostRosterField.arrivalGroup), [
      'order-7',
      'order-7',
    ]);
  });

  test('unverified provider hint keeps manual mapping available', () {
    final table = parseHostRosterFile(
      fileName: 'bookmyshow.csv',
      providerHint: ExternalBookingProvider.bookmyshow,
      bytes: Uint8List.fromList(
        utf8.encode('Customer Name,Mobile Number\nAsha Shah,9876543210'),
      ),
    );

    expect(table.adapter.adapterId, HostRosterAdapterId.sampleRequired);
    expect(table.adapter.support, HostRosterAdapterSupport.sampleRequired);
    expect(_names(table), ['Asha Shah']);
  });

  test('no column is guessed as the guest name', () {
    final table = parseHostRosterFile(
      fileName: 'guests.csv',
      bytes: Uint8List.fromList(utf8.encode('Phone\n9876543210')),
    );

    expect(table.suggestedMapping[HostRosterField.displayName], isNull);
  });

  test('file import keys are content-stable and change with mapped data', () {
    const first = EventAttendeeImportRow(
      rowId: '2',
      displayName: 'Asha Shah',
      status: EventAttendeeStatus.registered,
    );
    final original = hostRosterImportKey(
      format: EventAttendeeImportFormat.csv,
      rows: const [first],
    );
    expect(
      hostRosterImportKey(
        format: EventAttendeeImportFormat.csv,
        rows: const [first],
      ),
      original,
    );
    expect(
      hostRosterImportKey(
        format: EventAttendeeImportFormat.csv,
        rows: const [
          EventAttendeeImportRow(
            rowId: '2',
            displayName: 'Asha Shah updated',
            status: EventAttendeeStatus.registered,
          ),
        ],
      ),
      isNot(original),
    );
    expect(
      hostRosterImportKey(
        format: EventAttendeeImportFormat.csv,
        rows: const [
          EventAttendeeImportRow(
            rowId: '2',
            displayName: 'Asha Shah',
            cityMarketId: 'in-ka-bengaluru',
            status: EventAttendeeStatus.registered,
          ),
        ],
      ),
      isNot(original),
    );
    expect(
      hostRosterImportKey(
        format: EventAttendeeImportFormat.csv,
        rows: const [first],
        fileName: 'renamed.csv',
      ),
      isNot(original),
    );
    expect(
      hostRosterImportKey(
        format: EventAttendeeImportFormat.csv,
        rows: const [
          EventAttendeeImportRow(
            rowId: '2',
            displayName: 'Asha Shah',
            revenueAmountMinor: 125000,
            revenueCurrency: 'INR',
            revenueSource: EventAttendeeRevenueSource.hostEstimate,
            status: EventAttendeeStatus.registered,
          ),
        ],
      ),
      isNot(original),
    );
    expect(
      hostRosterImportKey(
        format: EventAttendeeImportFormat.csv,
        rows: const [
          EventAttendeeImportRow(
            rowId: '2',
            displayName: 'Asha Shah',
            arrivalGroup: 'order-7',
            status: EventAttendeeStatus.registered,
          ),
        ],
      ),
      isNot(original),
    );
  });

  test('amount and currency columns are recognized and amounts read', () {
    final mapping = suggestHostRosterMapping(const [
      'Name',
      'Email',
      'Amount Paid',
      'Currency',
    ]);
    expect(mapping[HostRosterField.revenueAmount], 2);
    expect(mapping[HostRosterField.revenueCurrency], 3);
    expect(parseHostRosterRevenueAmountMinor('1,250.50'), 125050);
    expect(parseHostRosterRevenueAmountMinor('50.00'), 5000);
    expect(parseHostRosterRevenueAmountMinor('₹2,500'), 250000);
    expect(parseHostRosterRevenueAmountMinor('-5'), isNull);
  });

  test('verified headers override a conflicting provider hint', () {
    final table = parseHostRosterFile(
      fileName: 'eventbrite.csv',
      providerHint: ExternalBookingProvider.luma,
      bytes: Uint8List.fromList(
        utf8.encode(
          'First Name,Last Name,Email,Order ID,Ticket Type,Attendee Status\n'
          'Asha,Shah,asha@example.com,12345,General,Attending',
        ),
      ),
    );

    expect(table.adapter.adapterId, HostRosterAdapterId.eventbriteV1);
    expect(table.adapter.hintedAdapterId, HostRosterAdapterId.lumaV1);
    expect(table.adapter.providerMismatch, isTrue);
  });

  test('a 251-row upload keeps every row for the reader to count', () {
    final csv = StringBuffer('Name,Phone\n');
    for (var i = 0; i < 251; i++) {
      csv.writeln('Guest $i,+919000${i.toString().padLeft(6, '0')}');
    }
    final table = parseHostRosterFile(
      fileName: 'large-roster.csv',
      bytes: Uint8List.fromList(utf8.encode(csv.toString())),
    );
    expect(table.rows, hasLength(251));
  });

  test('file size guard rejects oversized uploads before parsing', () {
    expect(
      () => parseHostRosterFile(
        fileName: 'large.csv',
        bytes: Uint8List(maxHostRosterFileBytes + 1),
      ),
      throwsA(
        isA<HostRosterImportException>().having(
          (error) => error.issue,
          'issue',
          HostRosterImportIssue.fileTooLarge,
        ),
      ),
    );
  });

  test('XLSX parser selects the best-matching guest worksheet', () {
    final archive = Archive()
      ..addFile(
        ArchiveFile.string(
          'xl/sharedStrings.xml',
          '<?xml version="1.0"?>'
              '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
              '<si><t>Instructions</t></si><si><t>Export generated</t></si>'
              '<si><t>Guest Name</t></si><si><t>Phone</t></si>'
              '<si><t>Asha Shah</t></si><si><t>9876543210</t></si>'
              '</sst>',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'xl/worksheets/sheet1.xml',
          '<?xml version="1.0"?>'
              '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
              '<sheetData>'
              '<row r="1"><c r="A1" t="s"><v>0</v></c>'
              '<c r="B1" t="s"><v>1</v></c></row>'
              '</sheetData></worksheet>',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'xl/worksheets/sheet2.xml',
          '<?xml version="1.0"?>'
              '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
              '<sheetData>'
              '<row r="1"><c r="A1" t="s"><v>2</v></c>'
              '<c r="B1" t="s"><v>3</v></c></row>'
              '<row r="2"><c r="A2" t="s"><v>4</v></c>'
              '<c r="B2" t="s"><v>5</v></c></row>'
              '</sheetData></worksheet>',
        ),
      );
    final bytes = ZipEncoder().encode(archive);

    final table = parseHostRosterFile(
      fileName: 'guests.xlsx',
      bytes: Uint8List.fromList(bytes),
    );
    expect(table.worksheetCount, 2);
    expect(_names(table), ['Asha Shah']);
    expect(_column(table, HostRosterField.phone), ['9876543210']);
  });
}
