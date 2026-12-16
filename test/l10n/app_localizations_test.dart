import 'package:catch_dating_app/pages/frame/routing/shell/shell_chrome.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('resolves consumer and host navigation from semantic destinations', () {
    expect(
      AppShellNavigationDestination.consumerExplore.localizedLabel(l10n),
      'Explore',
    );
    expect(
      AppShellNavigationDestination.hostInbox.localizedLabel(l10n),
      'Inbox',
    );
  });

  test('uses ICU plural rules for counts', () {
    expect(l10n.coreCatchCountCopyEvents(count: 0), 'No events');
    expect(l10n.coreCatchCountCopyEvents(count: 1), '1 event');
    expect(l10n.coreCatchCountCopyEvents(count: 4), '4 events');
  });
}
