import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_host_app/organizer/organizer_body.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_host_app/today/host_todos.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart' show CatchBadge, CatchNotice;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/organizer/organizer_fixtures.dart';

const _records = [
  WebAddressRecord(
    type: WebAddressRecordType.cname,
    name: 'www.example-events.com',
    value: 'addresses.example.net',
  ),
  WebAddressRecord(
    type: WebAddressRecordType.txt,
    name: '_domain-verify.www.example-events.com',
    value: 'domain-verification=0123456789abcdef0123456789abcdef',
  ),
  WebAddressRecord(
    type: WebAddressRecordType.forward,
    name: 'example-events.com',
    value: 'https://www.example-events.com',
  ),
];

WebAddressStanding _standing(
  WebAddressStatus? status, {
  WebAddressProblem? problem,
  bool canManage = true,
}) => WebAddressStanding(
  available: true,
  canManage: canManage,
  address: status == null
      ? null
      : OrganizerWebAddress(
          hostname: 'www.example-events.com',
          registrableDomain: 'example-events.com',
          status: status,
          generation: 1,
          records: _records,
          problem: problem,
          liveUrl: status == WebAddressStatus.live
              ? 'https://www.example-events.com/'
              : null,
          addBy: DateTime(2027, 1, 5),
          removedAt: DateTime(2027, 1, 12),
        ),
);

class _Addresses extends Fake implements OrganizerWebAddressRepository {
  _Addresses(this.standing);

  WebAddressStanding standing;
  final sent = <String>[];
  Object? refusal;
  Object? readError;
  Future<void>? wait;
  WebAddressStanding? next;

  Future<WebAddressStanding> _answer(String call) async {
    sent.add(call);
    await wait;
    if (refusal case final refusal?) throw refusal;
    return standing = next ?? standing;
  }

  @override
  Future<WebAddressStanding> read(String organizerId) async {
    if (readError case final error?) throw error;
    return standing;
  }

  @override
  Future<WebAddressStanding> request(String organizerId, String hostname) =>
      _answer('request $hostname');

  @override
  Future<WebAddressStanding> check(
    String organizerId,
    OrganizerWebAddress address,
  ) => _answer('check ${address.hostname} ${address.generation}');

  @override
  Future<WebAddressStanding> remove(
    String organizerId,
    OrganizerWebAddress address,
  ) => _answer('remove ${address.hostname} ${address.generation}');
}

Future<void> _pump(
  WidgetTester tester,
  _Addresses addresses, {
  String uid = organizerOwnerUid,
  List<String?>? copied,
  bool opens = true,
  Object? copyError,
}) async {
  tester.view
    ..physicalSize = const Size(390, 1600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '${Routes.hostOrganizerScreen.path}?tab=webAddress',
    routes: [
      GoRoute(
        path: Routes.hostOrganizerScreen.path,
        name: Routes.hostOrganizerScreen.name,
        builder: (_, state) => hostOrganizerScreenForUri(state.uri),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value(uid)),
        watchOrganizerAccessProvider(
          'lantern-lane',
        ).overrideWithValue(const AsyncData(OrganizerAccess())),
        hostOperableOrganizersProvider(
          uid,
        ).overrideWithValue(AsyncData([lanternLane()])),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        watchHostProfileProvider(uid).overrideWith((ref) => Stream.value(null)),
        appPackageInfoProvider.overrideWith(
          (ref) => Future.error(StateError('no package info in tests')),
        ),
        organizerWebAddressRepositoryProvider.overrideWithValue(addresses),
        externalUrlLauncherProvider.overrideWithValue(
          (uri, {mode = LaunchMode.platformDefault}) async => opens,
        ),
        clipboardSetterProvider.overrideWithValue(
          (data) async =>
              copyError == null ? copied?.add(data.text) : throw copyError,
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: catchNoticeOverlayBuilder,
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

/// Taps Copy on one part of a record.
Future<void> _copyPart(WidgetTester tester, String part) async {
  final copy = find.descendant(
    of: find.byKey(ValueKey('web-address-$part')),
    matching: find.text('Copy'),
  );
  await tester.ensureVisible(copy);
  await tester.tap(copy);
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('a value that was not copied says so at its own record, until '
      'the next try', (tester) async {
    await _pump(
      tester,
      _Addresses(_standing(WebAddressStatus.waiting)),
      copyError: StateError('no clipboard'),
    );
    final failure = find.byType(CatchNotice);
    await _copyPart(tester, 'txt-value');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('web-address-record-txt')),
        matching: failure,
      ),
      findsOneWidget,
    );
    expect(failure, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('web-address-check')));
    await pumpFeatureUi(tester);
    expect(failure, findsNothing);
  });

  testWidgets('an owner adds an address and gets the settings to copy', (
    tester,
  ) async {
    final copied = <String?>[];
    final addresses = _Addresses(_standing(null))
      ..next = _standing(
        WebAddressStatus.waiting,
        problem: WebAddressProblem.ownershipMissing,
      );
    await _pump(tester, addresses, copied: copied);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('web-address-field')),
        matching: find.byType(EditableText),
      ),
      ' www.example-events.com ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('web-address-add')));
    await pumpFeatureUi(tester);

    expect(addresses.sent, ['request www.example-events.com']);
    expect(
      find.widgetWithText(CatchBadge, 'Waiting for settings'),
      findsOneWidget,
    );
    expect(find.textContaining('We can’t find the TXT record'), findsOneWidget);
    expect(find.textContaining('Add them by 5 Jan.'), findsOneWidget);
    // Names are given the way most providers ask for them.
    expect(find.text('www'), findsOneWidget);
    expect(find.text('_domain-verify.www'), findsOneWidget);
    expect(find.text('example-events.com'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('web-address-txt-value')),
        matching: find.text('Copy'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(copied, ['domain-verification=0123456789abcdef0123456789abcdef']);
  });

  testWidgets('a refused address keeps what was typed and says why', (
    tester,
  ) async {
    const reason = 'Another organizer already uses that address.';
    final addresses = _Addresses(_standing(null))
      ..refusal = FirebaseFunctionsException(
        code: 'already-exists',
        message: reason,
      );
    await _pump(tester, addresses);
    await tester.enterText(find.byType(EditableText), 'www.example-events.com');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('web-address-add')));
    await pumpFeatureUi(tester);
    expect(find.text(reason), findsOneWidget);
    expect(find.text('www.example-events.com'), findsOneWidget);
  });

  testWidgets('an address that did not open is said on the page', (
    tester,
  ) async {
    await _pump(
      tester,
      _Addresses(_standing(WebAddressStatus.live)),
      opens: false,
    );
    await tester.tap(find.byKey(const ValueKey('web-address-open')));
    await pumpFeatureUi(tester);
    expect(find.text('That link didn’t open. Try again.'), findsOneWidget);
  });

  testWidgets('a removal that fails is said, whatever was opened meanwhile', (
    tester,
  ) async {
    final answer = Completer<void>();
    final addresses = _Addresses(_standing(WebAddressStatus.live))
      ..wait = answer.future
      ..refusal = FirebaseFunctionsException(
        code: 'failed-precondition',
        message: 'This address can’t be removed yet.',
      );
    await _pump(tester, addresses);
    final remove = find.byKey(const ValueKey('web-address-remove'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('Remove')),
    );
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(addresses.sent, hasLength(1));
    await tester.tap(find.byKey(const ValueKey('web-address-open')));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    answer.complete();
    await pumpFeatureUi(tester);
    expect(find.text('This address can’t be removed yet.'), findsOneWidget);
  });

  testWidgets('Add another says when the page could not be read again', (
    tester,
  ) async {
    final addresses = _Addresses(_standing(WebAddressStatus.ended));
    await _pump(tester, addresses);
    addresses.readError = StateError('offline');
    await tester.tap(find.byKey(const ValueKey('web-address-another')));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.byKey(const ValueKey('web-address-another')), findsOneWidget);
  });

  testWidgets('Check now looks for the settings and shows the live address', (
    tester,
  ) async {
    final addresses = _Addresses(
      _standing(
        WebAddressStatus.waiting,
        problem: WebAddressProblem.routingElsewhere,
      ),
    )..next = _standing(WebAddressStatus.live);
    await _pump(tester, addresses);
    expect(find.textContaining('points somewhere else'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('web-address-check')));
    await pumpFeatureUi(tester);

    expect(addresses.sent, ['check www.example-events.com 1']);
    expect(
      find.widgetWithText(CatchBadge, 'Your address is live'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('web-address-open')), findsOneWidget);
    expect(find.byKey(const ValueKey('web-address-check')), findsNothing);
  });

  testWidgets('removing asks first, then lists what to delete', (tester) async {
    final addresses = _Addresses(_standing(WebAddressStatus.live))
      ..next = _standing(WebAddressStatus.ended);
    await _pump(tester, addresses);

    await tester.tap(find.byKey(const ValueKey('web-address-remove')));
    await pumpFeatureUi(tester);
    expect(find.text('Remove www.example-events.com?'), findsOneWidget);
    expect(addresses.sent, isEmpty);
    await tester.tap(find.text('Remove'));
    await pumpFeatureUi(tester);

    expect(addresses.sent, ['remove www.example-events.com 1']);
    expect(
      find.widgetWithText(CatchBadge, 'Your address is removed'),
      findsOneWidget,
    );
    expect(find.textContaining('Add these'), findsNothing);
    expect(find.text('CNAME record'), findsOneWidget);
    expect(find.byKey(const ValueKey('web-address-remove')), findsNothing);

    addresses.standing = _standing(null);
    await tester.tap(find.byKey(const ValueKey('web-address-another')));
    await pumpFeatureUi(tester);
    expect(find.byKey(const ValueKey('web-address-field')), findsOneWidget);
  });

  testWidgets('a paused address can only be read', (tester) async {
    await _pump(
      tester,
      _Addresses(
        _standing(WebAddressStatus.paused, problem: WebAddressProblem.paused),
      ),
    );
    expect(find.textContaining('Contact support'), findsOneWidget);
    expect(find.byKey(const ValueKey('web-address-remove')), findsNothing);
    expect(find.byKey(const ValueKey('web-address-check')), findsNothing);
  });

  testWidgets('a host who is not the owner is told who to ask', (tester) async {
    final addresses = _Addresses(_standing(null));
    await _pump(tester, addresses, uid: organizerHostUid);
    expect(find.byKey(const ValueKey('web-address-field')), findsNothing);
  });

  testWidgets('the Organizer tab shows the row only once it can be used', (
    tester,
  ) async {
    Future<void> show(
      WebAddressStanding? standing, {
      HostAttentionItem? todo,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Material(
            child: OrganizerTeamSection(
              state: OrganizerState(
                organizer: lanternLane(),
                isOwner: true,
                can: OrganizerPermission.values.toSet(),
                webAddress: standing,
              ),
              todos: HostTodos(items: [?todo]),
              onAction: (_) {},
            ),
          ),
        ),
      );
    }

    await show(null);
    expect(find.text('Web address'), findsNothing);
    await show(const WebAddressStanding(available: false, canManage: false));
    expect(find.text('Web address'), findsNothing);
    await show(_standing(null));
    expect(find.text('Show your page at an address you own'), findsOneWidget);
    await show(
      _standing(WebAddressStatus.waiting),
      todo: HostAttentionItem.onPhone(
        HostAttentionKind.webAddressUnfinished,
        sourceId: 'org-1',
        dueAt: organizerNow,
        context: const HostAttentionContext(
          subjectLabel: 'www.example-events.com',
        ),
      ),
    );
    expect(
      find.text('www.example-events.com doesn’t open your page yet'),
      findsOneWidget,
    );
    expect(find.text('To do'), findsOneWidget);
    // While we look at it there is nothing for the owner to do.
    await show(
      _standing(WebAddressStatus.waiting, problem: WebAddressProblem.review),
    );
    expect(find.text('www.example-events.com'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.text('To do'), findsNothing);
  });
}
