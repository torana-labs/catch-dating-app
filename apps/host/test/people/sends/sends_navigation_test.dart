import 'dart:async';

import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/sends/new_message_body.dart';
import 'package:catch_host_app/people/sends/sends_body.dart';
import 'package:catch_host_app/people/sends/sends_detail_body.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';

/// Campaign reports that arrive when the test says so.
class _Reports extends Fake implements HostAudienceController {
  final asked = <String, Completer<HostCampaign>>{};

  @override
  Future<HostCampaign> getCampaignReport({
    required String organizerId,
    required String campaignId,
  }) => (asked[campaignId] = Completer<HostCampaign>()).future;

  void answer(String campaignId) => asked[campaignId]!.complete(
    HostCampaign(
      organizerId: peopleOrganizer.id,
      campaignId: campaignId,
      status: 'completed',
      revision: 1,
      audienceCounts: const HostCampaignCounts({'total': 3, 'reachable': 3}),
      deliveryCounts: const HostCampaignCounts({}),
      senderStatus: 'active',
      templateStatus: 'APPROVED',
      canApprove: false,
      canDispatch: false,
      blockers: const {},
    ),
  );
}

final _sends = HostSendsState(
  history: LivePages(
    items: [
      HostCampaignSendSummary(
        campaignId: 'c-1',
        name: 'November invite',
        status: 'completed',
        segments: const {},
        templateId: 'next_event',
        templateName: 'Next event',
        audienceCounts: const HostCampaignCounts({'reachable': 3}),
        deliveryCounts: const HostCampaignCounts({}),
        scheduledAt: null,
        dispatchedAt: null,
        activityAt: peopleNow,
      ),
    ],
    hasMore: false,
  ),
  historyStatus: HostSendsReadStatus.ready,
  tasks: const LivePages(items: [], hasMore: false),
  tasksStatus: HostSendsReadStatus.ready,
  quota: 2,
  quotaStatus: HostSendsReadStatus.ready,
);

/// Opens Sends over a page to go back to.
Future<_Reports> _open(
  WidgetTester tester,
  Widget sends, {
  double width = 390,
}) async {
  final reports = _Reports();
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...hostPeopleCaptureOverrides(sends: _sends),
        hostAudienceControllerProvider.overrideWithValue(reports),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => sends)),
            child: const Text('Open sends'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open sends'));
  await tester.pump();
  // A report that is still on its way keeps its placeholder moving.
  await pumpFeatureUiFor(tester, const Duration(seconds: 1));
  return reports;
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Back'));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('from a report opened in Messages, back leaves even after New '
      'campaign', (tester) async {
    final reports = await _open(
      tester,
      HostSendsScreen(initialCampaignId: 'c-1', now: peopleNow),
    );
    reports.answer('c-1');
    await pumpFeatureUi(tester);
    await tester.tap(find.text('New campaign'));
    await pumpFeatureUi(tester);
    expect(find.byType(HostNewMessageBody), findsOneWidget);

    await _back(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(HostSendsScreen), findsNothing);
  });

  testWidgets('beside the list, the open send is marked in it', (tester) async {
    final reports = await _open(
      tester,
      HostSendsScreen(now: peopleNow),
      width: 1024,
    );
    CatchLinkRow row() => tester.widget(
      find.byKey(const ValueKey<String>('host-send-campaign-c-1')),
    );
    expect(row().selected, isFalse);
    await tester.tap(find.text('November invite'));
    await tester.pump();
    reports.answer('c-1');
    await pumpFeatureUi(tester);
    expect(row().selected, isTrue);
  });

  testWidgets('back closes the open send first, then leaves', (tester) async {
    final reports = await _open(tester, HostSendsScreen(now: peopleNow));
    await tester.tap(find.text('November invite'));
    await tester.pump();
    reports.answer('c-1');
    await pumpFeatureUi(tester);
    expect(find.byType(HostSendsCampaignSection), findsOneWidget);

    await _back(tester);
    expect(find.byType(HostSendsBody), findsOneWidget);
    await _back(tester);
    expect(find.byType(HostSendsScreen), findsNothing);
  });

  testWidgets('a report that arrives late never replaces what was opened '
      'since', (tester) async {
    final reports = await _open(tester, HostSendsScreen(now: peopleNow));
    await tester.tap(find.text('November invite'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-sends-new-message')));
    await tester.pump();
    reports.answer('c-1');
    await pumpFeatureUi(tester);
    expect(find.byType(HostNewMessageBody), findsOneWidget);
    expect(find.byType(HostSendsCampaignSection), findsNothing);
  });

  testWidgets('a report that could not be read says so at its row', (
    tester,
  ) async {
    final reports = await _open(tester, HostSendsScreen(now: peopleNow));
    await tester.tap(find.text('November invite'));
    await tester.pump();
    reports.asked['c-1']!.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('November invite'), findsOneWidget);
  });
}
