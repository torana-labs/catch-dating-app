import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';

void main() {
  testWidgets('a campaign opened from Messages that will not load says so and '
      'can be tried again', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final commands = _Commands();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostPeopleCaptureOverrides(),
          hostAudienceControllerProvider.overrideWithValue(commands),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HostSendsScreen(
            now: peopleNow,
            initialCampaignId: 'campaign-1',
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    // Once: the page says it, with no notice repeating it.
    expect(find.text('We couldn’t load this message'), findsOneWidget);
    expect(commands.asked, ['campaign-1']);

    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(commands.asked, ['campaign-1', 'campaign-1']);
    expect(find.text('We couldn’t load this message'), findsOneWidget);
  });
}

class _Commands extends Fake implements HostAudienceController {
  final asked = <String>[];

  @override
  Future<HostCampaign> getCampaignReport({
    required String organizerId,
    required String campaignId,
  }) async {
    asked.add(campaignId);
    throw StateError('The report was refused');
  }
}
