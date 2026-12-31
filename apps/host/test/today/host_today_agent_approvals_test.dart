import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_payments/data/organizer_refunds_repository.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _request = AgentApproval(
  id: 'ap_1',
  organizerId: 'org-1',
  agentName: 'Example Agent',
  headline: 'Update to 38 guests of Harbor Night Run',
  lines: const [],
  previewHash: 'hash-1',
  askedAt: todayNow,
  approveBy: todayNow.add(const Duration(days: 1)),
);

void main() {
  test('an unread list is no all-clear, and a failed one leaves the rest '
      'standing', () {
    const today = HostTodayState(status: HostTodayStatus.empty);
    HostTodayNeedsYou needs(CatchAsyncState<List<AgentApproval>>? read) =>
        hostTodayWithAgentApprovals(today, read).needsYou;

    final asked = needs(CatchAsyncState.data([_request, _request]));
    expect(asked.agentApprovals?.headline, _request.headline);
    expect(asked.agentApprovals?.count, 2);
    expect(asked.checking, isFalse);

    expect(needs(const CatchAsyncState.loading()).checking, isTrue);
    expect(needs(null).checking, isFalse);

    final failed = needs(
      CatchAsyncState.error(StateError('offline'), StackTrace.empty),
    );
    expect(failed.agentApprovals, isNull);
    expect(failed.checking, isFalse);
    expect(failed.failed, isFalse);
  });

  for (final fails in [false, true]) {
    testWidgets('Today asks the server once while it stays open'
        '${fails ? ', also when that fails' : ''}', (tester) async {
      final agents = _Agents(fails: fails);
      final refunds = _Refunds(fails: fails);
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          hostOperableOrganizersProvider(
            'host-1',
          ).overrideWithValue(AsyncData([buildOrganizer(id: 'org-1')])),
          hostOrganizerSelectionProvider(
            'host-1',
          ).overrideWithBuild((ref, notifier) => null),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          hostTodayControllerProvider.overrideWith(
            (ref, request) =>
                const HostTodayState(status: HostTodayStatus.empty),
          ),
          agentConnectionsRepositoryProvider.overrideWithValue(agents),
          organizerRefundsRepositoryProvider.overrideWithValue(refunds),
        ],
      );
      addTearDown(container.dispose);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HostTodayScreen(now: todayNow),
          ),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
      }

      expect(agents.reads, 1);
      expect(refunds.reads, 1);
      expect(find.text('Make 1 refund'), fails ? findsNothing : findsOneWidget);
      expect(
        find.text(_request.headline),
        fails ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await pumpFeatureUiFor(tester, const Duration(minutes: 3));
    });
  }
}

class _Agents extends Fake implements AgentConnectionsRepository {
  _Agents({required this.fails});

  final bool fails;
  int reads = 0;

  @override
  Future<List<AgentApproval>> approvals() async {
    reads++;
    if (fails) throw StateError('offline');
    return [_request];
  }
}

class _Refunds extends Fake implements OrganizerRefundsRepository {
  _Refunds({required this.fails});

  final bool fails;
  int reads = 0;

  @override
  Future<List<OrganizerRefund>> list({required String organizerId}) async {
    reads++;
    if (fails) throw StateError('offline');
    return [
      OrganizerRefund(
        source: OrganizerRefundSource.publicEvent,
        paymentId: 'pp_1',
        amountMinor: 120000,
        currency: 'INR',
        dueSince: todayNow,
      ),
    ];
  }
}
