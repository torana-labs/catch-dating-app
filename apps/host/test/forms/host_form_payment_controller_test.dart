import 'dart:async';

import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';

class _Repository extends Fake implements HostFormsRepository {
  final actions = <HostFormPaymentConnectionAction>[];
  bool available = true;
  List<HostFormPaymentConnection> connections = [];
  final connectionIds = <String?>[];
  Completer<HostFormPaymentSetup>? pending;
  @override
  Future<HostFormPaymentSetup> managePaymentConnection({
    required String organizerId,
    required HostFormPaymentConnectionAction action,
    String? connectionId,
  }) async {
    expect(organizerId, 'org_test');
    actions.add(action);
    connectionIds.add(connectionId);
    if (pending case final request?) return request.future;
    return HostFormPaymentSetup(
      available: available,
      connections: connections,
      authorizationUri: action == HostFormPaymentConnectionAction.begin
          ? Uri.parse('https://auth.razorpay.com/authorize?state=opaque')
          : null,
    );
  }
}

void main() {
  final provider = hostFormPaymentControllerProvider('org_test');
  ProviderContainer setup(_Repository repository, List<Uri> opened) {
    final container = ProviderContainer(
      overrides: [
        hostFormsRepositoryProvider.overrideWithValue(repository),
        externalLinkControllerProvider.overrideWithValue(
          ExternalLinkController((
            uri, {
            mode = LaunchMode.platformDefault,
          }) async {
            opened.add(uri);
            return true;
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    return container;
  }

  test(
    'OAuth return refreshes authoritative setup without assuming success',
    () async {
      final repository = _Repository();
      final opened = <Uri>[];
      final container = setup(repository, opened);
      await container.read(provider.future);
      await container.read(provider.notifier).connect();
      expect(repository.actions, [
        HostFormPaymentConnectionAction.list,
        HostFormPaymentConnectionAction.begin,
        HostFormPaymentConnectionAction.list,
      ]);
      expect(opened.single.host, 'auth.razorpay.com');
      expect(container.read(provider).requireValue.setup.connections, isEmpty);
      expect(container.read(provider).requireValue.pending, isFalse);
    },
  );

  test(
    'unconfigured setup cannot start OAuth, and a command goes after the one '
    'that runs',
    () async {
      final repository = _Repository()..available = false;
      final opened = <Uri>[];
      final container = setup(repository, opened);
      await container.read(provider.future);
      await container.read(provider.notifier).connect();
      expect(repository.actions, [HostFormPaymentConnectionAction.list]);
      repository.available = true;
      await container.read(provider.notifier).refresh();
      repository.pending = Completer<HostFormPaymentSetup>();
      final refresh = container.read(provider.notifier).refresh();
      final connect = container.read(provider.notifier).connect();
      final again = container.read(provider.notifier).connect();
      await pumpEventQueue();
      Iterable<Object> begun() => repository.actions.where(
        (a) => a == HostFormPaymentConnectionAction.begin,
      );
      expect(begun(), isEmpty);
      final failed = repository.pending!;
      repository.pending = Completer<HostFormPaymentSetup>();
      failed.completeError(StateError('unavailable'));
      await refresh;
      await pumpEventQueue();
      final answer = container.read(provider).requireValue;
      expect(answer.setup.available, isTrue);
      expect(answer.running, HostFormPaymentConnectionAction.begin);
      final begin = repository.pending!;
      repository.pending = null;
      begin.complete(
        HostFormPaymentSetup(
          available: true,
          connections: const [],
          authorizationUri: Uri.parse('https://auth.razorpay.com/authorize'),
        ),
      );
      await Future.wait([connect, again]);
      expect(begun(), hasLength(1));
      expect(opened, hasLength(1));
      expect(container.read(provider).requireValue.pending, isFalse);
    },
  );
  test(
    'check connection refreshes the selected fee account without changing merchants',
    () async {
      final repository = _Repository()
        ..connections = [
          for (final id in ['newest', 'selected'])
            HostFormPaymentConnection(
              connectionId: id,
              status: HostFormPaymentConnectionStatus.ready,
              mode: HostFormPaymentMode.test,
              accountId: 'acc_$id',
              webhookVerified: true,
            ),
        ];
      final container = setup(repository, []);
      await container.read(provider.future);
      await container.read(provider.notifier).refresh('selected');
      expect(repository.actions.last, HostFormPaymentConnectionAction.refresh);
      expect(repository.connectionIds.last, 'selected');
    },
  );

  test(
    'reconnect disconnects accounts that cannot take payments, then starts OAuth',
    () async {
      HostFormPaymentConnection connection(
        String id,
        HostFormPaymentConnectionStatus status, {
        String? lastErrorCode,
      }) => HostFormPaymentConnection(
        connectionId: id,
        status: status,
        mode: HostFormPaymentMode.test,
        accountId: 'acc_$id',
        webhookVerified: true,
        lastErrorCode: lastErrorCode,
      );
      final repository = _Repository()
        ..connections = [
          connection(
            'refresh_failed',
            HostFormPaymentConnectionStatus.ready,
            lastErrorCode: 'refreshRejected',
          ),
          connection('stuck', HostFormPaymentConnectionStatus.needsAttention),
          connection('old', HostFormPaymentConnectionStatus.disconnected),
        ];
      final opened = <Uri>[];
      final container = setup(repository, opened);
      final initial = await container.read(provider.future);
      expect(
        initial.setup.connectionState,
        HostPaymentConnectionState.needsReconnect,
      );
      await container.read(provider.notifier).reconnect();
      expect(repository.actions, [
        HostFormPaymentConnectionAction.list,
        HostFormPaymentConnectionAction.disconnect,
        HostFormPaymentConnectionAction.disconnect,
        HostFormPaymentConnectionAction.begin,
        HostFormPaymentConnectionAction.list,
      ]);
      expect(repository.connectionIds.sublist(1, 4), [
        'refresh_failed',
        'stuck',
        null,
      ]);
      expect(opened.single.host, 'auth.razorpay.com');
    },
  );

  group('HostPaymentConnectionState', () {
    HostPaymentConnectionState of(
      List<(HostFormPaymentConnectionStatus, bool)> connections,
    ) => HostPaymentConnectionState.fromConnections([
      for (final (status, ready) in connections) (status: status, ready: ready),
    ]);

    test('no connection document means not connected', () {
      expect(of(const []), HostPaymentConnectionState.notConnected);
      expect(
        of(const [(HostFormPaymentConnectionStatus.disconnected, false)]),
        HostPaymentConnectionState.notConnected,
      );
    });

    test('each document status maps to where the provider stands', () {
      expect(
        of(const [(HostFormPaymentConnectionStatus.connecting, false)]),
        HostPaymentConnectionState.connecting,
      );
      expect(
        of(const [(HostFormPaymentConnectionStatus.ready, true)]),
        HostPaymentConnectionState.ready,
      );
      expect(
        of(const [(HostFormPaymentConnectionStatus.needsAttention, false)]),
        HostPaymentConnectionState.needsReconnect,
      );
      // `ready` that fails the server's readiness check needs reconnecting.
      expect(
        of(const [(HostFormPaymentConnectionStatus.ready, false)]),
        HostPaymentConnectionState.needsReconnect,
      );
    });

    test('one ready connection wins; a stuck one beside a pending one does '
        'not', () {
      expect(
        of(const [
          (HostFormPaymentConnectionStatus.needsAttention, false),
          (HostFormPaymentConnectionStatus.ready, true),
        ]),
        HostPaymentConnectionState.ready,
      );
      expect(
        of(const [
          (HostFormPaymentConnectionStatus.connecting, false),
          (HostFormPaymentConnectionStatus.needsAttention, false),
          (HostFormPaymentConnectionStatus.disconnected, false),
        ]),
        HostPaymentConnectionState.needsReconnect,
      );
    });

    test('a setup reads its own connections the same way', () {
      expect(
        const HostFormPaymentSetup(
          available: true,
          connections: [],
        ).connectionState,
        HostPaymentConnectionState.notConnected,
      );
      expect(
        const HostFormPaymentSetup(
          available: true,
          connections: [
            HostFormPaymentConnection(
              connectionId: 'webhook_pending',
              status: HostFormPaymentConnectionStatus.ready,
              mode: HostFormPaymentMode.live,
              accountId: 'acc_LanternLane',
              webhookVerified: false,
            ),
          ],
        ).connectionState,
        HostPaymentConnectionState.needsReconnect,
      );
    });
  });
}
