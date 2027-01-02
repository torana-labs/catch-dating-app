import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/errors/app_error_message.dart' as error_copy;
import 'package:catch_platform/errors/app_error_message.dart'
    hide appErrorDescriptor;
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

AppErrorDescriptor appErrorDescriptor(
  Object error, {
  AppErrorContext context = AppErrorContext.generic,
}) => error_copy.appErrorDescriptor(error, l10n: _l10n, context: context);

void main() {
  group('appErrorDescriptor', () {
    test('describes retryable network failures', () {
      const error = NetworkException(
        'timeout',
        'That took too long. Try again.',
      );

      final descriptor = appErrorDescriptor(error);

      expect(descriptor.title, 'We can’t connect');
      expect(descriptor.message, 'That took too long. Try again.');
      expect(descriptor.icon, CatchIcons.offline);
      expect(descriptor.retryable, isTrue);
      expect(descriptor.retryLabel, 'Try again');
      expect(descriptor.severity, AppErrorSeverity.warning);
    });

    test('only a cause nobody knows leaves the picture out', () {
      expect(appErrorDescriptor(StateError('x')).icon, isNull);
      // These have words of their own, which being offline may not replace.
      for (final code in [
        writeOutcomeUnknownCode,
        'local-journal-unavailable',
      ]) {
        final error = BackendOperationException(
          code: code,
          message: 'x',
          context: const BackendErrorContext(
            service: BackendService.functions,
            action: 'save',
          ),
        );
        expect(appErrorDescriptor(error).icon, isNotNull, reason: code);
      }
    });

    test('describes validation failures as non-retryable user fixes', () {
      const error = ValidationException('Enter a valid phone number.');

      final descriptor = appErrorDescriptor(
        error,
        context: AppErrorContext.auth,
      );

      expect(descriptor.title, 'Check your details');
      expect(
        descriptor.message,
        'Check the highlighted details and try again.',
      );
      expect(descriptor.icon, CatchIcons.note);
      expect(descriptor.retryable, isFalse);
    });

    test('uses context-specific titles and retry labels for load failures', () {
      const error = BackendOperationException(
        code: 'unavailable',
        message: 'Unable to load messages right now. Please try again.',
        context: BackendErrorContext(
          service: BackendService.firestore,
          action: 'load messages',
          resource: 'matches',
        ),
        retryable: true,
      );

      final descriptor = appErrorDescriptor(
        error,
        context: AppErrorContext.chat,
      );

      expect(descriptor.title, 'These messages didn’t load');
      expect(descriptor.retryLabel, 'Try again');
      expect(descriptor.retryable, isTrue);
    });

    test('does not expose debug metadata in user-facing copy', () {
      const error = BackendOperationException(
        code: 'invalid-argument',
        message: 'Unable to create event right now. Please try again.',
        debugMessage:
            'functions.create event failed with cloud_functions/invalid-argument: '
            'eventSuccessDefaults: must NOT have additional properties',
        context: BackendErrorContext(
          service: BackendService.functions,
          action: 'create event',
          resource: 'events',
        ),
      );

      final descriptor = appErrorDescriptor(
        error,
        context: AppErrorContext.event,
      );

      expect(descriptor.message, 'Something went wrong. Try again.');
      expect(descriptor.message, isNot(contains('[DEBUG]')));
      expect(descriptor.message, isNot(contains('firebase_functions')));
      expect(descriptor.message, isNot(contains('additional properties')));
    });

    test('uses catches copy for swipe load failures', () {
      const error = BackendOperationException(
        code: 'swipe-candidates-timeout',
        message: 'Swipe profiles are taking too long to load.',
        context: BackendErrorContext(
          service: BackendService.firestore,
          action: 'load swipe candidates',
          resource: 'swipe_candidates',
        ),
        retryable: true,
      );

      final descriptor = appErrorDescriptor(
        error,
        context: AppErrorContext.swipes,
      );

      expect(descriptor.title, 'These people didn’t load');
      expect(descriptor.retryLabel, 'Try again');
      expect(descriptor.retryable, isTrue);
    });

    test('uses Explore copy for Firestore index setup failures', () {
      const error = BackendOperationException(
        code: 'failed-precondition',
        message:
            'This list is still getting set up. Please try again in a moment.',
        debugMessage: 'Firestore query requires a composite required index.',
        context: BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch clubs by location',
          resource: 'clubs',
        ),
        retryable: true,
      );

      final descriptor = appErrorDescriptor(
        error,
        context: AppErrorContext.explore,
      );

      expect(descriptor.title, 'Explore didn’t load');
      expect(
        descriptor.message,
        'Explore is still being set up. Try again in a moment.',
      );
      expect(descriptor.retryLabel, 'Try again');
      expect(descriptor.retryable, isTrue);
    });

    test('uses Forms copy when the Forms callable is unavailable', () {
      const error = BackendOperationException(
        code: 'callable-unavailable',
        message: 'This feature is not available right now. Please try again.',
        context: BackendErrorContext(
          service: BackendService.functions,
          action: 'load organizer forms',
          resource: 'organizer_forms',
        ),
        retryable: true,
      );

      final descriptor = appErrorDescriptor(
        error,
        context: AppErrorContext.forms,
      );

      expect(descriptor.title, 'Your forms didn’t load');
      expect(
        descriptor.message,
        'Forms aren’t working right now. Try again in a moment.',
      );
      expect(descriptor.retryLabel, 'Try again');
      expect(descriptor.retryable, isTrue);
    });

    test('uses response copy when the response callable is unavailable', () {
      const error = BackendOperationException(
        code: 'callable-unavailable',
        message: 'This feature is not available right now. Please try again.',
        context: BackendErrorContext(
          service: BackendService.functions,
          action: 'load organizer form responses',
          resource: 'organizer_forms',
        ),
        retryable: true,
      );

      final descriptor = appErrorDescriptor(
        error,
        context: AppErrorContext.formResponses,
      );

      expect(descriptor.title, 'These answers didn’t load');
      expect(
        descriptor.message,
        'Answers aren’t loading right now. Try again in a moment.',
      );
      expect(descriptor.retryLabel, 'Try again');
      expect(descriptor.retryable, isTrue);
    });

    test('describes storage and external action failures', () {
      final upload = appErrorDescriptor(
        const StorageException(
          'Unable to upload right now. Please check your connection and try again.',
          retryable: true,
        ),
      );
      expect(upload.title, 'Upload failed');
      expect(upload.icon, CatchIcons.upload);
      expect(upload.retryLabel, 'Try upload again');

      final external = appErrorDescriptor(
        const ExternalActionException('Could not open that link.'),
      );
      expect(external.title, 'That didn’t work');
      expect(external.icon, CatchIcons.openExternal);
      expect(external.retryable, isFalse);
    });

    test('a payment that may have gone through never invites a second', () {
      const unconfirmed = PaymentFailedException(
        'Your payment is being confirmed.',
        reason: PaymentFailureReason.unconfirmed,
      );
      final shown = appErrorDescriptor(unconfirmed);
      expect(shown.title, 'We’re still checking your payment');
      expect(shown.message, contains('don’t pay again'));
      for (final error in const [
        unconfirmed,
        PaymentVerificationFailedException(),
      ]) {
        expect(appErrorDescriptor(error).retryLabel, 'Check again');
      }
      expect(
        appErrorDescriptor(const PaymentFailedException('Declined')).retryLabel,
        'Try payment again',
      );
    });

    test('has nothing to add under a title that says it all', () {
      final unknown = appErrorDescriptor(StateError('no detail'));
      expect(unknown.title, 'Something went wrong');
      expect(unknown.message, 'Something went wrong. Try again.');
      expect(unknown.detail, isNull);

      final offline = appErrorDescriptor(
        const NetworkException('timeout', 'That took too long. Try again.'),
      );
      expect(offline.detail, offline.message);
    });

    test('keeps payment and event booking product errors distinct', () {
      expect(
        appErrorDescriptor(const PaymentVerificationFailedException()).title,
        'We couldn’t check your payment',
      );
      expect(
        appErrorDescriptor(
          const EventBookingFailedException('This event is full.'),
        ).title,
        'You can’t book this right now',
      );
    });
  });
}
