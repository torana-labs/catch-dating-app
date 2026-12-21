import 'package:catch_host_app/presentation/payments/host_key_connection_controller.dart';
import 'package:catch_host_app/presentation/payments/host_key_connection_section.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
      expect(_badge('Not set up'), findsOneWidget);
      expect(_input(tester).obscureText, isTrue);
      expect(_field(tester, 'Connect Khalti').onTap, isNull);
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
    expect(_badge('Ready'), findsOneWidget);
    expect(find.text('Khalti merchant account'), findsOneWidget);
    expect(_field(tester, 'Khalti merchant account').body, contains('Live'));
    expect(find.text('No Khalti merchant account yet?'), findsNothing);
    expect(
      _field(tester, 'Connect Khalti').body,
      contains('replaces the one in use'),
    );

    await tester.ensureVisible(find.text('Check again'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Check again'));
    expect(calls.checked, ['kpc_example']);

    final disconnectRow = find.descendant(
      of: find.byType(CatchField),
      matching: find.text('Disconnect account'),
    );
    await tester.ensureVisible(disconnectRow);
    await pumpFeatureUi(tester);
    await tester.tap(disconnectRow);
    await pumpFeatureUi(tester);
    expect(
      find.textContaining('stops new checkouts through Khalti'),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(CatchButton),
        matching: find.text('Disconnect account'),
      ),
    );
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
      expect(_badge('Needs a fresh key'), findsOneWidget);
      expect(find.text('Paste a fresh key'), findsOneWidget);
      expect(
        find.textContaining('Khalti no longer accepts the key you saved'),
        findsOneWidget,
      );
      expect(
        _field(tester, 'Khalti merchant account').body,
        contains('Test mode'),
      );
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
    expect(find.byType(CatchLocalizedErrorState), findsOneWidget);
  });

  testWidgets('a running command blocks every action', (tester) async {
    await _pump(
      tester,
      settle: false,
      state: HostKeyConnectionState(
        connections: [_connection(OrganizerKeyConnectionStatus.ready)],
        pending: true,
      ),
    );
    await tester.enterText(_inputFinder, 'live_secret_key_example');
    await tester.pump();
    expect(_field(tester, 'Connect Khalti').onTap, isNull);
    expect(_field(tester, 'Check again').onTap, isNull);
    expect(_field(tester, 'Disconnect account').onTap, isNull);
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

CatchField _field(WidgetTester tester, String title) =>
    tester.widget<CatchField>(
      find.byWidgetPredicate((w) => w is CatchField && w.title == title),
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
