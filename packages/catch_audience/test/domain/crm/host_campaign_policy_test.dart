import 'package:catch_audience/domain/crm/host_campaign_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a name Meta keeps reads as words', () {
    expect(hostCampaignPlainName('first_name'), 'First name');
    expect(hostCampaignPlainName('inviteUrl'), 'Invite url');
    expect(hostCampaignPlainName('1'), '1');
    expect(hostCampaignPlainName('_'), '_');
  });
}
