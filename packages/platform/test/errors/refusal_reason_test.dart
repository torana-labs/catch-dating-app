import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/refusal_reason.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

Object _refused(String code, String message) => normalizeBackendError(
  FirebaseFunctionsException(code: code, message: message),
  context: const BackendErrorContext(
    service: BackendService.functions,
    action: 'book',
  ),
);

String _said(String code, String message) =>
    appErrorMessage(_refused(code, message), l10n: _l10n);

void main() {
  test('people read why the server refused', () {
    for (final (code, message) in [
      (
        'failed-precondition',
        'This event is full. You can join the waitlist instead.',
      ),
      ('resource-exhausted', 'An organizer can have up to 5 plans.'),
      ('aborted', 'This form changed on another tab. Reload and try again.'),
      ('already-exists', 'This phone number is already on the guest list.'),
      ('invalid-argument', 'That email is not complete.'),
      (
        'failed-precondition',
        'WhatsApp only allows a reply within 24 hours of their last message.',
      ),
    ]) {
      expect(_said(code, message), message);
      expect(
        appErrorDescriptor(_refused(code, message), l10n: _l10n).title,
        'You can’t do that right now',
      );
    }
  });

  test('words about our own records are never shown', () {
    for (final message in [
      'Guest seat identity needs reconciliation.',
      'The live-control revision limit has been reached.',
      'A valid applicationUid is required.',
      'connection_closed',
      'Practice response rejected: ',
      '',
    ]) {
      expect(refusalReason(_refused('failed-precondition', message)), isNull);
      expect(
        _said('failed-precondition', message),
        _l10n.coreAppErrorMessageCannotFinish,
      );
    }
  });

  test('a failure is not a refusal', () {
    for (final code in ['internal', 'unavailable', 'permission-denied']) {
      expect(refusalReason(_refused(code, 'This event is full.')), isNull);
    }
  });
}
