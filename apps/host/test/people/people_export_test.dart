import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_menu.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:share_plus/share_plus.dart' show ShareParams;

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';

/// Export on People: the old Customers screen's audience export, carried
/// onto the redesigned People tab.
void main() {
  // A phone keeps it in the three-dot menu.
  Future<void> export(WidgetTester tester) async {
    await tester.tap(find.byType(HostPeopleMenu));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Export people'));
  }

  Future<_Probe> pump(
    WidgetTester tester, {
    Object? failure,
    Size size = const Size(390, 1240),
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final probe = _Probe(failure: failure);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostPeopleCaptureOverrides(),
          ...overrides,
          hostCustomersControllerProvider.overrideWithValue(probe.customers),
          externalShareControllerProvider.overrideWithValue(
            ExternalShareController(probe.share),
          ),
        ],
        child: MaterialApp(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              CatchNoticeOverlay(child: child ?? const SizedBox.shrink()),
          home: const HostPeopleScreen(),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return probe;
  }

  testWidgets('Export shares this list as a CSV with how many it holds', (
    tester,
  ) async {
    final probe = await pump(tester);
    await export(tester);
    await pumpFeatureUi(tester);

    expect(probe.customers.organizerIds, [peopleOrganizer.id]);
    expect(probe.customers.queries.single.search, isNull);
    final shared = probe.shared.single;
    expect(shared.subject, '${Brand.name} audience export');
    expect(shared.text, '42 organizer contacts.');
    expect(shared.fileNameOverrides, ['audience.csv']);
  });

  testWidgets('a phone exports what the search shows', (tester) async {
    final probe = await pump(
      tester,
      overrides: [
        hostPeopleControllerProvider(
          HostPeopleRequest(organizerId: peopleOrganizer.id, search: 'Kabir'),
        ).overrideWithValue(peopleState(search: 'Kabir')),
      ],
    );
    await tester.enterText(find.byType(EditableText), 'Kabir');
    await pumpFeatureUi(tester);
    await export(tester);
    await pumpFeatureUi(tester);
    expect(probe.customers.queries.single.search, 'Kabir');
  });

  testWidgets('a truncated export says it reached the limit', (tester) async {
    final probe = await pump(tester);
    probe.customers.truncated = true;
    await export(tester);
    await pumpFeatureUi(tester);
    expect(
      probe.shared.single.text,
      'This export reached the 2,500-contact safety limit.',
    );
  });

  testWidgets('a failed export says so and Export works again', (tester) async {
    final probe = await pump(tester, failure: StateError('export failed'));
    await export(tester);
    await pumpFeatureUi(tester);
    expect(probe.shared, isEmpty);
    expect(find.byType(CatchNotice), findsWidgets);
    final menu = tester.widget<HostPeopleMenu>(find.byType(HostPeopleMenu));
    expect(menu.onExport, isNotNull);
  });

  testWidgets('wide windows export from the list header', (tester) async {
    final probe = await pump(tester, size: hostPeopleDesktopSize);
    await tester.tap(find.byKey(const ValueKey<String>('host-people-export')));
    await pumpFeatureUi(tester);
    expect(probe.customers.organizerIds, [peopleOrganizer.id]);
    expect(probe.shared, hasLength(1));
  });
}

class _Probe {
  _Probe({Object? failure}) : customers = _Customers(failure: failure);

  final _Customers customers;
  final shared = <ShareParams>[];

  Future<void> share(ShareParams params) async => shared.add(params);
}

class _Customers extends Fake implements HostCustomersController {
  _Customers({this.failure});

  final Object? failure;
  bool truncated = false;
  final organizerIds = <String>[];
  final queries = <HostAudienceQuery>[];

  @override
  Future<HostAudienceExport> exportCustomers({
    required String organizerId,
    HostAudienceSegment? segment,
    HostAudienceQuery query = const HostAudienceQuery(),
  }) async {
    organizerIds.add(organizerId);
    queries.add(query);
    if (failure case final error?) throw error;
    return HostAudienceExport(
      fileName: 'audience.csv',
      csv: 'name\nRhea Kapoor\n',
      rowCount: 42,
      truncated: truncated,
    );
  }
}
