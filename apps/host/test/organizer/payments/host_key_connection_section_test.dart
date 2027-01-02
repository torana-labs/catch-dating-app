import 'package:catch_host_app/organizer/payments/host_key_connection_controller.dart';
import 'package:catch_host_app/organizer/payments/host_key_connection_section.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _secret = ValueKey<String>('host-key-connection-secret');

OrganizerKeyConnection _connection(
  OrganizerKeyConnectionStatus status, {
  OrganizerKeyConnectionMode mode = OrganizerKeyConnectionMode.live,
}) => OrganizerKeyConnection(
  connectionId: 'kpc_example',
  status: status,
  mode: mode,
  lastErrorCode: status == OrganizerKeyConnectionStatus.needsAttention
      ? 'keyRejected'
      : null,
);

class _Calls {
  final connected = <String>[];
  final checked = <String>[];
  final disconnected = <String>[];
  var refreshes = 0;
}

void main() {
  setUpAll(loadCatchTestFonts);

  for (final dark in [false, true]) {
    testWidgets('a new organizer pastes a key that is sent once and cleared '
        '$dark', (tester) async {
      final calls = await _pump(
        tester,
        dark: dark,
        textScale: dark ? 1 : 2,
        state: const HostKeyConnectionState(connections: []),
      );
      // Section titles render as a kicker, in capitals.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().toLowerCase() == 'khalti account',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('${Brand.name} never holds your money'),
        findsOneWidget,
      );
      expect(find.text('No Khalti merchant account yet?'), findsOneWidget);
      expect(_badge('Not connected'), findsOneWidget);
      expect(_input(tester).obscureText, isTrue);
      expect(_button(tester, 'Connect Khalti').onPressed, isNull);
      _readable(tester);

      await tester.enterText(_inputFinder, 'live_secret_key_example');
      await pumpFeatureUi(tester);
      // Obscured: no rendered text shows the key.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('live_secret_key_example'),
        ),
        findsNothing,
      );
      await tester.ensureVisible(find.text('Connect Khalti'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Connect Khalti'));
      await pumpFeatureUi(tester);

      expect(calls.connected, ['live_secret_key_example']);
      expect(_input(tester).controller.text, isEmpty);
      _readable(tester);
    });
  }

  testWidgets(
    'a key with a space inside cannot be sent; spaces around it can',
    (tester) async {
      await _pump(tester, state: const HostKeyConnectionState(connections: []));
      await tester.enterText(_inputFinder, 'live secret key example');
      await pumpFeatureUi(tester);
      expect(_button(tester, 'Connect Khalti').onPressed, isNull);
      expect(
        find.textContaining('This doesn’t look like a Khalti key.'),
        findsOneWidget,
      );

      await tester.enterText(_inputFinder, ' live_secret_key_example ');
      await pumpFeatureUi(tester);
      expect(_button(tester, 'Connect Khalti').onPressed, isNotNull);
    },
  );

  testWidgets('a ready account shows its mode, checks again and confirms '
      'disconnect', (tester) async {
    final calls = await _pump(
      tester,
      state: HostKeyConnectionState(
        connections: [
          _connection(OrganizerKeyConnectionStatus.ready),
          const OrganizerKeyConnection(
            connectionId: 'kpc_old',
            status: OrganizerKeyConnectionStatus.disconnected,
            mode: OrganizerKeyConnectionMode.live,
          ),
        ],
      ),
    );
    expect(_badge('Ready for payments'), findsOneWidget);
    expect(find.text('Live payments'), findsOneWidget);
    expect(find.text('No Khalti merchant account yet?'), findsNothing);
    expect(find.textContaining('replaces the one in use'), findsOneWidget);

    await tester.ensureVisible(find.text('Check again'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Check again'));
    expect(calls.checked, ['kpc_example']);

    await tester.ensureVisible(find.text('Disconnect account'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Disconnect account'));
    await pumpFeatureUi(tester);
    expect(
      find.textContaining('stops new checkouts through Khalti'),
      findsOneWidget,
    );
    expect(find.text('Disconnect Khalti?'), findsOneWidget);
    await tester.tap(find.text('Disconnect'));
    await pumpFeatureUi(tester);
    expect(calls.disconnected, ['kpc_example']);
    _readable(tester);
  });

  for (final dark in [false, true]) {
    testWidgets('a key Khalti no longer accepts asks for a fresh one $dark', (
      tester,
    ) async {
      await _pump(
        tester,
        dark: dark,
        textScale: dark ? 2 : 1,
        state: HostKeyConnectionState(
          connections: [
            _connection(
              OrganizerKeyConnectionStatus.needsAttention,
              mode: OrganizerKeyConnectionMode.test,
            ),
          ],
        ),
      );
      expect(_badge('Fresh key needed'), findsOneWidget);
      expect(find.text('Paste a fresh key'), findsOneWidget);
      expect(
        find.textContaining('Khalti no longer accepts the key you saved'),
        findsOneWidget,
      );
      expect(find.textContaining('Test mode'), findsOneWidget);
      _readable(tester);
    });
  }

  testWidgets('a refused key says so and keeps nothing', (tester) async {
    await _pump(
      tester,
      state: const HostKeyConnectionState(
        connections: [],
        error: OrganizerKeyRejectedException(
          OrganizerKeyPaymentProvider.khalti,
        ),
      ),
    );
    expect(
      find.textContaining('Khalti did not accept this key'),
      findsOneWidget,
    );
    expect(_input(tester).controller.text, isEmpty);
    _readable(tester);
  });

  testWidgets('another failure shows the payments error', (tester) async {
    await _pump(
      tester,
      state: HostKeyConnectionState(
        connections: const [],
        error: StateError('unavailable'),
      ),
    );
    expect(find.textContaining('Khalti did not accept'), findsNothing);
    expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
  });

  testWidgets('while a check runs, only its button shows it and the others '
      'are sent to go after it', (tester) async {
    final calls = await _pump(
      tester,
      settle: false,
      state: HostKeyConnectionState(
        connections: [_connection(OrganizerKeyConnectionStatus.ready)],
        running: HostKeyConnectionCommand.check,
      ),
    );
    expect(
      tester
          .widget<CatchButton>(
            find.byKey(const ValueKey('host-key-connection-check')),
          )
          .status,
      CatchButtonStatus.loading,
    );
    expect(_button(tester, 'Connect Khalti').status, CatchButtonStatus.idle);
    await tester.enterText(_inputFinder, 'live_secret_key_example');
    await tester.pump();
    await tester.ensureVisible(find.text('Connect Khalti'));
    await tester.pump();
    await tester.tap(find.text('Connect Khalti'));
    await tester.ensureVisible(find.text('Disconnect account'));
    await tester.pump();
    await tester.tap(find.text('Disconnect account'));
    await tester.pump();
    expect(calls.connected, ['live_secret_key_example']);
    expect(_input(tester).controller.text, isEmpty);
    expect(find.text('Disconnect Khalti?'), findsOneWidget);
  });
}

final _inputFinder = find.descendant(
  of: find.byKey(_secret),
  matching: find.byType(EditableText),
);

EditableText _input(WidgetTester tester) =>
    tester.widget<EditableText>(_inputFinder);

Finder _badge(String label) =>
    find.byWidgetPredicate((w) => w is CatchBadge && w.label == label);

CatchButton _button(WidgetTester tester, String label) =>
    tester.widget<CatchButton>(
      find.byWidgetPredicate((w) => w is CatchButton && w.label == label),
    );

Future<_Calls> _pump(
  WidgetTester tester, {
  required HostKeyConnectionState state,
  bool dark = false,
  double textScale = 1,
  bool settle = true,
}) async {
  final calls = _Calls();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: CatchScreen(
          topBar: const CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: 'Payments',
          ),
          body: CatchPageBody.screen(
            lane: CatchPageBodySize.reading,
            child: HostKeyConnectionSection(
              provider: OrganizerKeyPaymentProvider.khalti,
              state: state,
              onConnect: calls.connected.add,
              onCheck: calls.checked.add,
              onDisconnect: calls.disconnected.add,
              onRefresh: () => calls.refreshes++,
            ),
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await pumpFeatureUi(tester);
  } else {
    await tester.pump();
  }
  return calls;
}

void _readable(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: paragraph.text.toPlainText(),
    );
  }
}
