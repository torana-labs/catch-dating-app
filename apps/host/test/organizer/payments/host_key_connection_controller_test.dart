import 'dart:async';

import 'package:catch_host_app/organizer/payments/host_key_connection_controller.dart';
import 'package:catch_payments/data/organizer_key_connection_repository.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _ready = OrganizerKeyConnection(
  connectionId: 'kpc_ready',
  status: OrganizerKeyConnectionStatus.ready,
  mode: OrganizerKeyConnectionMode.live,
);

const _rejected = OrganizerKeyConnection(
  connectionId: 'kpc_rejected',
  status: OrganizerKeyConnectionStatus.needsAttention,
  mode: OrganizerKeyConnectionMode.live,
  lastErrorCode: 'keyRejected',
);

class _Repository extends Fake implements OrganizerKeyConnectionRepository {
  final calls = <String>[];
  final keys = <String>[];
  List<OrganizerKeyConnection> connections = const [];
  Object? error;
  Completer<List<OrganizerKeyConnection>>? pending;

  Future<List<OrganizerKeyConnection>> _answer(
    OrganizerKeyPaymentProvider provider,
    String organizerId,
    String call,
  ) async {
    expect(provider, OrganizerKeyPaymentProvider.khalti);
    expect(organizerId, 'org_test');
    calls.add(call);
    if (pending case final request?) return request.future;
    if (error case final failure?) throw failure;
    return connections;
  }

  @override
  Future<List<OrganizerKeyConnection>> list({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
  }) => _answer(provider, organizerId, 'list');

  @override
  Future<List<OrganizerKeyConnection>> connect({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
    required String secretKey,
  }) {
    keys.add(secretKey);
    return _answer(provider, organizerId, 'connect');
  }

  @override
  Future<List<OrganizerKeyConnection>> check({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
    required String connectionId,
  }) => _answer(provider, organizerId, 'check $connectionId');

  @override
  Future<List<OrganizerKeyConnection>> disconnect({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
    required String connectionId,
  }) => _answer(provider, organizerId, 'disconnect $connectionId');
}

void main() {
  final provider = hostKeyConnectionControllerProvider(
    'org_test',
    OrganizerKeyPaymentProvider.khalti,
  );

  ProviderContainer setUp(_Repository repository) {
    final container = ProviderContainer(
      overrides: [
        organizerKeyConnectionRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    return container;
  }

  test('reads the connections, then connects with the trimmed key', () async {
    final repository = _Repository();
    final container = setUp(repository);
    final first = await container.read(provider.future);
    expect(first.connections, isEmpty);
    expect(first.ready, isFalse);

    repository.connections = const [_ready];
    await container.read(provider.notifier).connect('  live_secret_key_1  ');

    expect(repository.calls, ['list', 'connect']);
    expect(repository.keys, ['live_secret_key_1']);
    final state = container.read(provider).requireValue;
    expect(state.connections, [_ready]);
    expect(state.ready, isTrue);
    expect(state.running, isNull);
    expect(state.error, isNull);
  });

  test('a blank key sends nothing', () async {
    final repository = _Repository();
    final container = setUp(repository);
    await container.read(provider.future);
    await container.read(provider.notifier).connect('   ');
    expect(repository.calls, ['list']);
  });

  test(
    'a rejected key keeps the earlier connections and reports why',
    () async {
      final repository = _Repository()..connections = const [_ready];
      final container = setUp(repository);
      await container.read(provider.future);

      repository.error = const OrganizerKeyRejectedException(
        OrganizerKeyPaymentProvider.khalti,
      );
      await container.read(provider.notifier).connect('not_a_live_key');

      final state = container.read(provider).requireValue;
      expect(state.error, isA<OrganizerKeyRejectedException>());
      expect(state.connections, [_ready]);
      expect(state.running, isNull);
    },
  );

  test('check and disconnect name the connection', () async {
    final repository = _Repository()..connections = const [_rejected];
    final container = setUp(repository);
    final first = await container.read(provider.future);
    expect(first.needsNewKey, isTrue);

    await container.read(provider.notifier).check('kpc_rejected');
    repository.connections = const [
      OrganizerKeyConnection(
        connectionId: 'kpc_rejected',
        status: OrganizerKeyConnectionStatus.disconnected,
        mode: OrganizerKeyConnectionMode.live,
      ),
    ];
    await container.read(provider.notifier).disconnect('kpc_rejected');

    expect(repository.calls, [
      'list',
      'check kpc_rejected',
      'disconnect kpc_rejected',
    ]);
    final state = container.read(provider).requireValue;
    expect(state.live, isEmpty);
    expect(state.needsNewKey, isFalse);
  });

  test('another command goes after the one that runs, the same one only '
      'once', () async {
    final repository = _Repository();
    final container = setUp(repository);
    await container.read(provider.future);

    repository.pending = Completer<List<OrganizerKeyConnection>>();
    final connect = container.read(provider.notifier).connect('live_key_1');
    expect(container.read(provider).requireValue.running, isNotNull);
    final check = container.read(provider.notifier).check('kpc_ready');
    final again = container.read(provider.notifier).check('kpc_ready');
    await pumpEventQueue();
    expect(repository.calls, ['list', 'connect']);

    repository.pending!.complete(const [_ready]);
    await Future.wait([connect, check, again]);
    expect(repository.calls, ['list', 'connect', 'check kpc_ready']);
    expect(container.read(provider).requireValue.running, isNull);
    expect(container.read(provider).requireValue.connections, [_ready]);
  });

  test('trying again keeps what failed until the answer is in', () async {
    final repository = _Repository()..connections = const [_ready];
    final container = setUp(repository);
    await container.read(provider.future);
    repository.error = StateError('offline');
    await container.read(provider.notifier).check('kpc_ready');
    repository.pending = Completer<List<OrganizerKeyConnection>>();
    final refresh = container.read(provider.notifier).refresh();
    var state = container.read(provider).requireValue;
    expect(state.running, HostKeyConnectionCommand.refresh);
    expect(state.error, isNotNull);
    repository.pending!.complete(const [_ready]);
    await refresh;
    state = container.read(provider).requireValue;
    expect(state.running, isNull);
    expect(state.error, isNull);
  });
}
