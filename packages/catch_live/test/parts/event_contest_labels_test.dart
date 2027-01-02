import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a clock says long times in hours', () {
    final l10n = AppLocalizationsEn();
    expect(contestClock(l10n, 3), '3 min left');
    expect(contestClock(l10n, 0), 'Time is up');
    expect(contestClock(l10n, -6), '6 min over');
    expect(contestClock(l10n, -60), '1 hour over');
    expect(contestClock(l10n, 195), '3 h 15 min left');
  });
}
