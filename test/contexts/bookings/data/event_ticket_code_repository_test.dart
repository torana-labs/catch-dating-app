import 'package:catch_dating_app/contexts/bookings/data/event_ticket_code_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no place and codes off are answers; other failures fail the read', () {
    expect(
      isNoTicketAnswer(
        code: 'failed-precondition',
        details: const {'reason': 'noPlace'},
      ),
      isTrue,
    );
    expect(
      isNoTicketAnswer(
        code: 'unavailable',
        details: const {'reason': 'ticketKeysUnavailable'},
      ),
      isTrue,
    );
    expect(isNoTicketAnswer(code: 'unavailable', details: null), isFalse);
    expect(
      isNoTicketAnswer(
        code: 'failed-precondition',
        details: const {'reason': 'invalidTicket'},
      ),
      isFalse,
    );
    expect(isNoTicketAnswer(code: 'internal', details: null), isFalse);
  });
}
