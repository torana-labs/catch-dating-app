import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments/host_onboarded_connection_controller.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_payments/data/host_payment_account_repository.dart';
import 'package:catch_payments/data/payment_callable_responses.dart';
import 'package:catch_payments/domain/host_payment_account.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';

/// The connection document `refreshStripeHostPaymentAccount` returns, as
/// functions/src/domain/payments/stripeHostAccounts.ts writes it.
Map<String, Object?> _document({
  String status = 'ready',
  String onboarding = 'complete',
  bool charges = true,
  bool payouts = true,
  List<String> currentlyDue = const [],
  List<String> pastDue = const [],
  String? disabledReason,
  String? lastErrorCode,
  Object? disconnectedAt,
}) => {
  'organizerId': 'org_test',
  'provider': 'stripe',
  'connection': 'hostedOnboarding',
  'mode': 'test',
  'status': status,
  'accountId': 'acct_1Fictional',
  'publicToken': null,
  'secretVersionResource': null,
  'tokenExpiresAt': null,
  'webhookId': null,
  'webhookUrl': null,
  'webhookVerifiedAt': null,
  'connectedByUid': 'uid_owner',
  'revision': 3,
  'refreshLeaseUntil': null,
  'createdAt': <String, Object?>{},
  'updatedAt': <String, Object?>{},
  'disconnectedAt': disconnectedAt,
  'lastErrorCode': lastErrorCode,
  'onboarding': {
    'country': 'US',
    'defaultCurrency': 'USD',
    'chargesEnabled': charges,
    'payoutsEnabled': payouts,
    'detailsSubmitted': true,
    'status': onboarding,
    'disabledReason': disabledReason,
    'requirementsCurrentlyDue': currentlyDue,
    'requirementsPastDue': pastDue,
    'requirementsPendingVerification': <String>[],
    'razorpayProductId': null,
    'lastProviderEventId': null,
  },
};

HostPaymentAccountConnection? _parse(Map<String, Object?>? document) =>
    HostPaymentAccountRefreshCallableResponse.fromCallableData({
      'connection': document,
    }).connection;

HostPaymentConnectionState _stateOf(Map<String, Object?>? document) =>
    HostOnboardedConnectionState(connection: _parse(document)).connectionState;

class _Repository extends Fake implements HostPaymentAccountRepository {
  final calls = <String>[];
  Map<String, Object?>? document;
  Object? error;

  @override
  Future<HostPaymentAccountRefreshCallableResponse> refreshStatus({
    required String organizerId,
    required HostPaymentProvider provider,
  }) async {
    expect(organizerId, 'org_test');
    expect(provider, HostPaymentProvider.stripe);
    calls.add('refresh');
    if (error case final failure?) throw failure;
    return HostPaymentAccountRefreshCallableResponse.fromCallableData({
      'connection': document,
    });
  }

  @override
  Future<StripeHostOnboardingLinkCallableResponse> createOnboardingLink({
    required String organizerId,
    required HostPaymentProvider provider,
    required String country,
    required String defaultCurrency,
  }) async {
    expect(organizerId, 'org_test');
    calls.add('link $provider $country $defaultCurrency');
    if (error case final failure?) throw failure;
    document = _document(
      status: 'connecting',
      onboarding: 'pending',
      charges: false,
      payouts: false,
      currentlyDue: const ['external_account'],
    );
    return StripeHostOnboardingLinkCallableResponse.fromCallableData({
      'accountId': 'acct_1Fictional',
      'onboardingUrl': 'https://connect.stripe.test/setup/fictional',
    });
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  group('the refresh response', () {
    test('a ready, complete account is ready', () {
      final connection = _parse(_document())!;
      expect(connection.status, HostPaymentAccountConnectionStatus.ready);
      expect(connection.accountId, 'acct_1Fictional');
      expect(connection.ready, isTrue);
      expect(_stateOf(_document()), HostPaymentConnectionState.ready);
    });

    test('each status the server writes maps to the connection state', () {
      expect(
        _stateOf(
          _document(
            status: 'connecting',
            onboarding: 'pending',
            charges: false,
            payouts: false,
          ),
        ),
        HostPaymentConnectionState.connecting,
      );
      expect(
        _stateOf(
          _document(
            status: 'needsAttention',
            onboarding: 'restricted',
            pastDue: const ['individual.verification.document'],
          ),
        ),
        HostPaymentConnectionState.needsReconnect,
      );
      expect(
        _stateOf(_document(status: 'disconnected')),
        HostPaymentConnectionState.notConnected,
      );
      expect(_stateOf(null), HostPaymentConnectionState.notConnected);
    });

    test('ready status alone is not ready: the checkout check decides', () {
      for (final document in [
        _document(currentlyDue: const ['external_account']),
        _document(payouts: false),
        _document(disabledReason: 'requirements.past_due'),
        _document(lastErrorCode: 'accountRejected'),
      ]) {
        expect(_parse(document)!.ready, isFalse);
        expect(_stateOf(document), HostPaymentConnectionState.needsReconnect);
      }
      expect(
        _stateOf(_document(disconnectedAt: <String, Object?>{})),
        HostPaymentConnectionState.notConnected,
      );
    });

    test('no connection is an organizer who never started onboarding', () {
      final response =
          HostPaymentAccountRefreshCallableResponse.fromCallableData({
            'connection': null,
          });
      expect(response.connection, isNull);
    });

    test('a missing, empty or malformed response is unreadable', () {
      for (final data in <Object?>[
        null,
        <String, Object?>{},
        'connection',
        {'connection': 'acct_1Fictional'},
        {'connection': _document(status: 'pending')},
      ]) {
        expect(
          () =>
              HostPaymentAccountRefreshCallableResponse.fromCallableData(data),
          throwsA(
            isA<HostPaymentAccountRefreshCallableResponseFormatException>(),
          ),
          reason: '$data',
        );
      }
    });
  });

  group('the controller', () {
    final provider = hostOnboardedConnectionControllerProvider(
      'org_test',
      HostPaymentProvider.stripe,
    );

    ({ProviderContainer container, List<Uri> opened}) setUp(
      _Repository repository, {
      bool opens = true,
    }) {
      final opened = <Uri>[];
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          hostPaymentAccountRepositoryProvider.overrideWithValue(repository),
          externalUrlLauncherProvider.overrideWithValue((
            uri, {
            mode = LaunchMode.platformDefault,
          }) async {
            opened.add(uri);
            return opens;
          }),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      return (container: container, opened: opened);
    }

    test('reads the account through the refresh callable', () async {
      final repository = _Repository()..document = _document();
      final (:container, opened: _) = setUp(repository);
      final state = await container.read(provider.future);
      expect(repository.calls, ['refresh']);
      expect(state.connectionState, HostPaymentConnectionState.ready);
      expect(state.running, isNull);
      expect(state.error, isNull);
    });

    test('a failed first read is an error, not "not connected"', () async {
      final repository = _Repository()
        ..error = const ExternalActionException('offline');
      final (:container, opened: _) = setUp(repository);
      await expectLater(container.read(provider.future), throwsA(anything));
      expect(container.read(provider).hasError, isTrue);
      expect(container.read(provider).hasValue, isFalse);
    });

    test(
      'a failed refresh keeps the last read and reports the error',
      () async {
        final repository = _Repository()..document = _document();
        final (:container, opened: _) = setUp(repository);
        await container.read(provider.future);

        repository.error = const ExternalActionException('offline');
        await container.read(provider.notifier).refresh();

        final state = container.read(provider).requireValue;
        expect(state.connectionState, HostPaymentConnectionState.ready);
        expect(state.error, isA<ExternalActionException>());
        expect(state.running, isNull);
      },
    );

    test('connect opens the onboarding link, reads the account, and reads '
        'it again when the app comes back', () async {
      final repository = _Repository();
      final (:container, :opened) = setUp(repository);
      expect(
        (await container.read(provider.future)).connectionState,
        HostPaymentConnectionState.notConnected,
      );

      await container
          .read(provider.notifier)
          .connect(country: 'US', currency: 'USD');

      expect(opened, [
        Uri.parse('https://connect.stripe.test/setup/fictional'),
      ]);
      expect(repository.calls, [
        'refresh',
        'link HostPaymentProvider.stripe US USD',
        'refresh',
      ]);
      expect(
        container.read(provider).requireValue.connectionState,
        HostPaymentConnectionState.connecting,
      );

      // The organizer finishes onboarding in the browser and comes back.
      repository.document = _document();
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(repository.calls, hasLength(4));
      expect(
        container.read(provider).requireValue.connectionState,
        HostPaymentConnectionState.ready,
      );

      // Ready, it stops reading on every return.
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(repository.calls, hasLength(4));
    });

    test('Connect tapped while the account is read opens onboarding after '
        'it', () async {
      final repository = _Repository();
      final (:container, :opened) = setUp(repository);
      await container.read(provider.future);

      final read = container.read(provider.notifier).refresh();
      final connect = container
          .read(provider.notifier)
          .connect(country: 'US', currency: 'USD');
      expect(
        container.read(provider).requireValue.running,
        HostPaymentConnectionAction.refresh,
      );
      await Future.wait([read, connect]);
      expect(opened, hasLength(1));
      expect(repository.calls, [
        'refresh',
        'refresh',
        'link HostPaymentProvider.stripe US USD',
        'refresh',
      ]);
      expect(container.read(provider).requireValue.running, isNull);
    });

    test('a link that cannot open is an error, with no read', () async {
      final repository = _Repository();
      final (:container, :opened) = setUp(repository, opens: false);
      await container.read(provider.future);

      await container
          .read(provider.notifier)
          .connect(country: 'AU', currency: 'AUD');

      expect(opened, hasLength(1));
      expect(repository.calls, [
        'refresh',
        'link HostPaymentProvider.stripe AU AUD',
      ]);
      final state = container.read(provider).requireValue;
      expect(state.error, isA<ExternalActionException>());
      expect(state.connectionState, HostPaymentConnectionState.notConnected);
    });
  });
}
