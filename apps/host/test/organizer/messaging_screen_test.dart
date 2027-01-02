import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_host_app/organizer/messaging_screen.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const _organizerId = 'organizer-1';
const _uid = 'host-1';

class _Commands extends Fake implements HostAudienceController {
  final calls = <String>[];
  Map<String, String>? testVariables;
  Object? refusal;

  /// Holds a test until the screen's test lets it go.
  Completer<void>? gate;

  @override
  Future<HostMessagingSetup> disconnectWhatsapp({
    required String organizerId,
    required String connectionId,
  }) async {
    calls.add('disconnect:$connectionId');
    if (refusal case final refusal?) throw refusal;
    return _setup();
  }

  @override
  Future<HostMessagingSetup> sendWhatsappTest({
    required String organizerId,
    required String connectionId,
    required String templateId,
    required String toE164,
    required Map<String, String> templateVariables,
  }) async {
    calls.add('test:$templateId:$toE164');
    testVariables = templateVariables;
    if (gate case final gate?) await gate.future;
    if (refusal case final refusal?) throw refusal;
    return _setup();
  }
}

HostWhatsappTemplate _starter(String status) => HostWhatsappTemplate(
  templateId: 'starter-$status',
  name: 'event_payment_request',
  language: 'en',
  category: 'UTILITY',
  status: status,
  variableNames: const ['first_name', 'amount', 'pay_link'],
  hasMediaHeader: false,
  buttonKinds: const [],
);

Finder _button(String name) =>
    find.byKey(ValueKey<String>('organizer-messaging-$name'));

void main() {
  setUp(() {
    AppConfig.configureEntrypointRole(AppRole.host);
    AppConfig.configureEntrypointEnvironment(AppEnvironment.prod);
  });
  tearDown(() {
    AppConfig.resetEntrypointRoleOverrideForTesting();
    AppConfig.resetEntrypointEnvironmentOverrideForTesting();
  });

  final opened = <Uri>[];
  var opens = true;
  Future<_Commands> pump(
    WidgetTester tester,
    HostMessagingSetup Function() setup, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    opened.clear();
    opens = true;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final commands = _Commands();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(const AsyncData(_uid)),
          hostOperableOrganizersProvider(_uid).overrideWithValue(
            AsyncData([buildOrganizer(id: _organizerId, name: 'Lantern Lane')]),
          ),
          hostMessagingSetupProvider(
            _organizerId,
          ).overrideWith((_) async => setup()),
          hostAudienceControllerProvider.overrideWithValue(commands),
          externalUrlLauncherProvider.overrideWithValue((
            uri, {
            mode = LaunchMode.platformDefault,
          }) async {
            opened.add(uri);
            return opens;
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: catchNoticeOverlayBuilder(context, child),
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const OrganizerMessagingScreen(organizerId: _organizerId),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return commands;
  }

  testWidgets('says so where no number can be connected', (tester) async {
    await pump(tester, () => _setup(providerConfigured: false));
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Messages come from ${Brand.name}'), findsOneWidget);
    expect(find.textContaining('right now'), findsOneWidget);
    expect(_button('connect'), findsNothing);
  });

  testWidgets('on a phone, Connect opens this screen in the browser and the '
      'number shows once the app is back', (tester) async {
    HostWhatsappConnection? connection;
    await pump(tester, () => _setup(connection: connection));
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.textContaining('opens your browser'), findsOneWidget);
    // Said before connecting, not after.
    expect(
      find.textContaining('add our wording to your account'),
      findsOneWidget,
    );

    await tester.tap(_button('connect'));
    await pumpFeatureUi(tester);
    expect(opened.single.fragment, '/host/organizer/$_organizerId/messaging');
    expect(opened.single.host, AppConfig.hostWebAppUrl!.host);

    connection = _connection();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await pumpFeatureUi(tester);
    expect(find.text('Messages come from you'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('a development app never opens the live web app', (tester) async {
    AppConfig.configureEntrypointEnvironment(AppEnvironment.dev);
    await pump(tester, _setup);
    expect(_button('connect'), findsNothing);
    expect(find.textContaining('right now'), findsOneWidget);
  });

  testWidgets('a connected number shows whose it is and what it sent, with no '
      'charge', (tester) async {
    await pump(tester, () => _setup(connection: _connection(counts: true)));
    expect(find.text('Lantern Lane'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(find.text('286'), findsOneWidget);
    expect(find.text('279'), findsOneWidget);
    expect(find.text('251'), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    expect(find.textContaining('emplate'), findsNothing);
    expect(find.textContaining('shared number'), findsNothing);
  });

  testWidgets('Disconnect lines up with the card when it wraps', (
    tester,
  ) async {
    await pump(
      tester,
      () => _setup(
        connection: _connection(status: 'testing', testStatus: 'notSent'),
        templates: const [_simplest],
      ),
      size: const Size(320, 844),
      textScale: 2,
    );
    final words = tester.getRect(find.text('Disconnect'));
    expect(
      words.top,
      greaterThan(tester.getRect(_button('openManager')).bottom),
      reason: 'the two buttons no longer wrap at this size',
    );
    expect(
      words.left,
      moreOrLessEquals(tester.getRect(find.text('Lantern Lane')).left),
    );
  });

  testWidgets('Disconnect says what stops and waits for a yes', (tester) async {
    final commands = await pump(
      tester,
      () => _setup(connection: _connection()),
    );
    await tester.tap(_button('disconnect'));
    await pumpFeatureUi(tester);
    expect(find.textContaining('stop coming from your number'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpFeatureUi(tester);
    expect(commands.calls, isEmpty);

    await tester.tap(_button('disconnect'));
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Disconnect'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(commands.calls, ['disconnect:connection-1']);
  });

  testWidgets('a new number needs a card, and a test proves it was added', (
    tester,
  ) async {
    var connection = _connection(status: 'testing', testStatus: 'notSent');
    final commands = await pump(
      tester,
      () => _setup(
        connection: connection,
        templates: const [_template, _simplest, _withPicture],
      ),
    );
    expect(find.text('One step left'), findsOneWidget);
    await tester.tap(find.text('Add a card at Meta'));
    await pumpFeatureUi(tester);
    expect(opened.single.host, 'business.facebook.com');

    expect(find.textContaining('Added it?'), findsOneWidget);
    expect(
      tester.widget<CatchButton>(_button('test')).onPressed,
      isNull,
      reason: 'no number yet',
    );
    await tester.ensureVisible(_button('phone'));
    await tester.enterText(_button('phone'), ' +91 98000-00001 ');
    await tester.pump();
    connection = _connection(status: 'testing', testStatus: 'pending');
    await tester.ensureVisible(_button('test'));
    await tester.tap(_button('test'));
    await pumpFeatureUi(tester);
    // The simplest approved message, never one that needs a picture.
    expect(commands.calls, ['test:template-2:+919800000001']);
    expect(commands.testVariables, {'name': '${Brand.name} test'});
  });

  testWidgets('Disconnect pressed while a test is sent waits for it', (
    tester,
  ) async {
    final commands = await pump(
      tester,
      () => _setup(
        connection: _connection(status: 'testing', testStatus: 'notSent'),
        templates: const [_simplest],
      ),
    );
    commands.gate = Completer<void>();
    await tester.ensureVisible(_button('phone'));
    await tester.enterText(_button('phone'), '98000 00001');
    await tester.pump();
    await tester.ensureVisible(_button('test'));
    await tester.tap(_button('test'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    await tester.ensureVisible(_button('disconnect'));
    await tester.tap(_button('disconnect'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Disconnect'),
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(commands.calls, hasLength(1));
    commands.gate!.complete();
    await pumpFeatureUi(tester);
    expect(commands.calls.last, 'disconnect:connection-1');
  });

  testWidgets('what Meta or the phone refuses is said on the page, and a new '
      'try clears it', (tester) async {
    final commands = await pump(
      tester,
      () => _setup(
        connection: _connection(status: 'testing', testStatus: 'notSent'),
        templates: const [_simplest],
      ),
    );
    opens = false;
    await tester.tap(find.text('Add a card at Meta'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);

    opens = true;
    await tester.tap(find.text('Add a card at Meta'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsNothing);

    commands.refusal = StateError('offline');
    await tester.ensureVisible(_button('phone'));
    await tester.enterText(_button('phone'), '98000 00001');
    await tester.pump();
    await tester.ensureVisible(_button('test'));
    await tester.tap(_button('test'));
    await pumpFeatureUi(tester);
    final said = find.byType(CatchNotice);
    expect(said, findsOneWidget);
    // By the test it is about, with the number still typed.
    expect(
      tester.getTopLeft(said).dy,
      greaterThan(tester.getTopLeft(_button('openManager')).dy),
    );
    expect(find.textContaining('98000'), findsWidgets);
  });

  testWidgets('a failure stays when the app is left and opened again', (
    tester,
  ) async {
    final commands = await pump(
      tester,
      () => _setup(connection: _connection()),
    );
    commands.refusal = StateError('offline');
    await tester.tap(_button('disconnect'));
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Disconnect'),
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
    final failure = find.byType(CatchNotice);
    expect(failure, findsOneWidget);
    // Coming back to the app reads the connection again.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await pumpFeatureUi(tester);
    expect(failure, findsOneWidget, reason: 'nobody has answered it yet');
  });

  testWidgets('a failure is over once the connection has moved on', (
    tester,
  ) async {
    var connection = _connection();
    final commands = await pump(tester, () => _setup(connection: connection));
    commands.refusal = StateError('offline');
    await tester.tap(_button('disconnect'));
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Disconnect'),
      ),
    );
    await pumpFeatureUi(tester);
    final failure = find.byType(CatchNotice);
    expect(failure, findsOneWidget);
    for (final status in ['tokenRevoked', 'active']) {
      connection = _connection(status: status);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpFeatureUi(tester);
      expect(failure, findsNothing);
    }
  });

  testWidgets('a test on its way is checked again until it arrives', (
    tester,
  ) async {
    var connection = _connection(status: 'testing', testStatus: 'pending');
    await pump(
      tester,
      () => _setup(connection: connection, templates: const [_simplest]),
    );
    expect(find.text('Checking'), findsOneWidget);
    connection = _connection();
    await pumpFeatureUiFor(tester, hostWhatsappTestCheckEvery);
    await pumpFeatureUi(tester);
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('a test Meta refused for want of a card says so', (tester) async {
    await pump(
      tester,
      () => _setup(
        connection: _connection(
          status: 'degraded',
          testStatus: 'failed',
          testFailure: 'paymentNeeded',
        ),
        templates: const [_simplest],
      ),
    );
    expect(find.textContaining('still needs a payment card'), findsOneWidget);
  });

  testWidgets('while Meta decides on the first message it says so and offers '
      'no test', (tester) async {
    await pump(
      tester,
      () => _setup(
        connection: _connection(status: 'testing', testStatus: 'notSent'),
        templates: [_starter('PENDING'), _starter('REJECTED')],
      ),
    );
    expect(find.text('Waiting for Meta'), findsOneWidget);
    expect(_button('test'), findsNothing);
    await tester.tap(find.text('Add a card at Meta'));
    await pumpFeatureUi(tester);
    expect(opened.single.path, contains('manage/home'));
  });

  testWidgets('a message Meta turned down leaves the host to write one', (
    tester,
  ) async {
    await pump(
      tester,
      () => _setup(
        connection: _connection(status: 'testing', testStatus: 'notSent'),
        templates: [_starter('REJECTED')],
      ),
    );
    expect(find.text('Waiting for Meta'), findsNothing);
    expect(find.text('Open WhatsApp Manager'), findsOneWidget);
    expect(_button('test'), findsNothing);
  });

  test('a test receipt names no real money', () {
    final values = organizerMessagingTestVariables(_starter('APPROVED'));
    expect(values.keys, _starter('APPROVED').variableNames);
    expect(values['amount'], '0');
    expect(values['pay_link'], AppConfig.publicSiteUrl.toString());
  });

  testWidgets('with no approved message it opens Meta’s message page', (
    tester,
  ) async {
    await pump(
      tester,
      () => _setup(
        connection: _connection(status: 'testing', testStatus: 'notSent'),
      ),
    );
    await tester.tap(find.text('Open WhatsApp Manager'));
    await pumpFeatureUi(tester);
    expect(opened.single.path, contains('message-templates'));
  });

  testWidgets('a number WhatsApp cut off offers Reconnect', (tester) async {
    await pump(
      tester,
      () => _setup(connection: _connection(status: 'tokenRevoked')),
    );
    expect(find.text('Needs reconnecting'), findsOneWidget);
    await tester.tap(find.text('Reconnect WhatsApp'));
    await pumpFeatureUi(tester);
    expect(opened, hasLength(1));
  });

  for (final (status, waiting) in [
    (null, false),
    ('active', false),
    ('testing', false),
    ('testing', true),
    ('tokenRevoked', false),
  ]) {
    testWidgets('fits a 320 screen at double text: ${status ?? 'none'}'
        '${waiting ? ', waiting' : ''}', (tester) async {
      await pump(
        tester,
        () => _setup(
          connection: status == null
              ? null
              : _connection(
                  status: status,
                  testStatus: 'notSent',
                  counts: true,
                ),
          templates: [if (waiting) _starter('PENDING') else _simplest],
        ),
        size: const Size(320, 640),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  }
}

const _template = HostWhatsappTemplate(
  templateId: 'template-1',
  name: 'event_invite',
  language: 'en',
  category: 'MARKETING',
  status: 'APPROVED',
  variableNames: ['name', 'invite_token', 'invite_url'],
  hasMediaHeader: false,
  buttonKinds: [],
);

const _simplest = HostWhatsappTemplate(
  templateId: 'template-2',
  name: 'hello',
  language: 'en',
  category: 'UTILITY',
  status: 'APPROVED',
  variableNames: ['name'],
  hasMediaHeader: false,
  buttonKinds: [],
);

const _withPicture = HostWhatsappTemplate(
  templateId: 'template-3',
  name: 'poster',
  language: 'en',
  category: 'MARKETING',
  status: 'APPROVED',
  variableNames: [],
  hasMediaHeader: true,
  buttonKinds: [],
);

HostWhatsappConnection _connection({
  String status = 'active',
  String testStatus = 'delivered',
  String? testFailure,
  bool counts = false,
}) => HostWhatsappConnection(
  connectionId: 'connection-1',
  status: status,
  displayPhoneNumber: '+91 98765 43210',
  verifiedName: 'Lantern Lane',
  qualityRating: 'GREEN',
  messagingLimitTier: 'TIER_1K',
  templateSyncStatus: 'ready',
  webhookStatus: 'healthy',
  testStatus: testStatus,
  testFailure: testFailure,
  messageCounts: counts
      ? const HostWhatsappMessageCounts(sent: 286, delivered: 279, read: 251)
      : null,
  revision: 1,
);

HostMessagingSetup _setup({
  bool providerConfigured = true,
  HostWhatsappConnection? connection,
  List<HostWhatsappTemplate> templates = const [],
}) => HostMessagingSetup(
  organizerId: _organizerId,
  providerConfigured: providerConfigured,
  embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
    appId: 'app-id',
    configId: 'config-id',
    graphVersion: 'v24.0',
  ),
  connection: connection,
  templates: templates,
);
