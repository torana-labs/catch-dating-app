import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'legacy forms remain free and fee edits preserve other answer policy',
    () {
      final definition = HostFormDefinition.fromMap(const {
        'title': 'Application',
        'futurePolicy': {'scope': 'organizer'},
      });
      expect(definition.payment, isNull);
      const fee = HostFormPayment(
        connectionId: 'rpc_test',
        amountPaise: 10050,
        description: 'Application fee',
        refundPolicy: 'Refunded if declined.',
      );
      final paid = definition.withPayment(fee).copyWith(title: 'Updated');
      expect(paid.payment!.amountPaise, 10050);
      expect(paid.payment!.toJson(), fee.toJson());
      expect(paid.toJson()['futurePolicy'], {'scope': 'organizer'});
      expect(paid.withPayment(null).payment, isNull);
      expect(
        () => HostFormPayment.fromMap({...fee.toJson(), 'amountPaise': 1.5}),
        throwsFormatException,
      );
      expect(
        () => HostFormPayment.fromMap({...fee.toJson(), 'currency': 'rupees'}),
        throwsFormatException,
      );
      // The currency comes from data: a Nepali fee keeps its own.
      final nepali = HostFormPayment.fromMap({
        ...fee.toJson(),
        'currency': 'NPR',
        'amountPaise': 50050,
      });
      expect(nepali.toJson()['currency'], 'NPR');
      expect(nepali.amountText, 'Rs 500.50');
    },
  );

  test('OAuth navigation accepts only the provider authorization endpoint', () {
    final payload = {
      'available': true,
      'connections': <Object?>[],
      'authorizationUrl': null,
    };
    const valid = 'https://auth.razorpay.com/authorize?state=one-use';
    expect(
      HostFormPaymentSetup.fromCallableData({
        ...payload,
        'authorizationUrl': valid,
      }).authorizationUri.toString(),
      valid,
    );
    for (final value in [
      'https://auth.razorpay.com.evil.test/authorize',
      'http://auth.razorpay.com/authorize',
      'https://user@auth.razorpay.com/authorize',
      'https://auth.razorpay.com:8443/authorize',
      'https://auth.razorpay.com/other',
      'javascript:alert(1)',
    ]) {
      expect(
        () => HostFormPaymentSetup.fromCallableData({
          ...payload,
          'authorizationUrl': value,
        }),
        throwsFormatException,
        reason: value,
      );
    }
  });

  test(
    'ready status alone cannot enable a fee without merchant webhook binding',
    () {
      final payload = {
        'connectionId': 'rpc_test',
        'mode': 'test',
        'status': 'ready',
        'accountId': 'acc_test',
        'webhookVerified': false,
      };
      expect(HostFormPaymentConnection.fromMap(payload).ready, isFalse);
      expect(
        HostFormPaymentConnection.fromMap({
          ...payload,
          'webhookVerified': true,
        }).ready,
        isTrue,
      );
      expect(
        HostFormPaymentConnection.fromMap({
          ...payload,
          'webhookVerified': true,
          'status': 'disconnected',
        }).ready,
        isFalse,
      );
    },
  );
}
