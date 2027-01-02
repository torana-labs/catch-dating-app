import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each refund choice names the time its policy gives', () {
    final l10n = AppLocalizationsEn();
    for (final (id, hours, time) in [
      (EventCancellationPolicyId.flexible, 6, 'p to 6 hours before'),
      (EventCancellationPolicyId.standard, 24, 'p to 24 hours before'),
      (EventCancellationPolicyId.strict, 72, 'p to 3 days before'),
    ]) {
      expect(policyFor(id).fullRefundUntilBeforeStart, Duration(hours: hours));
      expect(refundChoiceLabel(id, l10n), 'U$time');
      expect(l10n.hostCreateTermsRefunds(policy: id.name), 'Refunds u$time');
    }
  });
}
