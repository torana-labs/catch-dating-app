import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the guest router imports no Host screens', () {
    final router = repoFile(
      'apps/consumer/lib/routing/consumer_router.dart',
    ).readAsStringSync();

    expect(router, isNot(contains('package:catch_host_app/')));
    expect(
      router,
      isNot(
        contains("import 'package:catch_host_app/routing/host_router.dart'"),
      ),
    );
  });

  test('host router does not import host management form implementations', () {
    final router = repoFile(
      'apps/host/lib/routing/host_router.dart',
    ).readAsStringSync();

    expect(router, isNot(contains('organizers/presentation/create/')));
    expect(
      router,
      isNot(contains('events/presentation/create_event_screen.dart')),
    );
    expect(
      router,
      isNot(contains('hosts/presentation/organizer_management/create/')),
    );
    expect(
      router,
      isNot(contains('hosts/presentation/event_management/create/')),
    );
    expect(
      router,
      contains('hosts/onboarding/host_create_organizer_screen.dart'),
    );
    expect(router, contains('hosts/create/create_route_screen.dart'));
  });

  test('host management implementation files live outside consumer folders', () {
    expect(
      repoFile(
        'lib/organizers/presentation/create/create_organizer_screen.dart',
      ).existsSync(),
      isFalse,
    );
    expect(
      repoFile('lib/events/presentation/create_event_screen.dart').existsSync(),
      isFalse,
    );
    expect(
      repoFile(
        'lib/organizers/presentation/detail/organizer_host_management_controller.dart',
      ).existsSync(),
      isFalse,
    );
    expect(
      repoFile(
        'lib/payments/presentation/host_payment_account_card.dart',
      ).existsSync(),
      isFalse,
    );
    expect(
      repoFile('apps/host/lib/onboarding/setup_screen.dart').existsSync(),
      isTrue,
    );
    expect(
      repoFile('apps/host/lib/create/create_screen.dart').existsSync(),
      isTrue,
    );
    expect(
      repoFile(
        'apps/host/lib/organizer/team/host_team_management_controller.dart',
      ).existsSync(),
      isTrue,
    );
    expect(
      repoFile('apps/host/lib/organizer/payments_screen.dart').existsSync(),
      isTrue,
    );
  });
}
