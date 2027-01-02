import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/parts/host_roster_labels.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only a guest the host should look at is yellow', () {
    final l10n = AppLocalizationsEn();
    expect(
      [
        for (final signal in HostRosterInsightSignal.values)
          if (hostRosterLabelBadge(l10n, signal).tone == CatchBadgeTone.warning)
            signal,
      ],
      unorderedEquals([
        HostRosterInsightSignal.reEngaging,
        HostRosterInsightSignal.needsConfirmation,
      ]),
    );
  });
}
