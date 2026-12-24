import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<String>> built(
    WidgetTester tester, {
    required String? named,
    bool selected = true,
  }) async {
    final organizer = buildOrganizer(id: 'selected-organizer');
    final ids = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostOrganizerScopeProvider().overrideWithValue((
            scope: selected
                ? HostOrganizerScope(
                    uid: 'host-1',
                    organizers: [organizer],
                    organizer: organizer,
                  )
                : null,
            gap: selected ? null : HostOrganizerScopeGap.values.first,
            error: null,
          )),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: HostOrganizerRouteScreen(
            organizerId: named,
            builder: (_, organizerId) {
              ids.add(organizerId);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return ids;
  }

  testWidgets('a link that names an organizer opens for that one', (
    tester,
  ) async {
    expect(await built(tester, named: 'linked-organizer'), [
      'linked-organizer',
    ]);
  });

  for (final named in [null, '', '  ']) {
    testWidgets('a link naming "$named" opens for the selected organizer', (
      tester,
    ) async {
      expect(await built(tester, named: named), ['selected-organizer']);
    });
  }

  testWidgets('no screen is built for the empty id while none is selected', (
    tester,
  ) async {
    expect(await built(tester, named: null, selected: false), isEmpty);
  });
}
