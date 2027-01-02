import 'package:catch_payments/data/organizer_key_connection_repository.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_key_connection_controller.g.dart';

/// What the host can ask of a key-based connection.
enum HostKeyConnectionCommand { refresh, connect, check, disconnect }

/// An organizer's connections to one key-based provider, as the server last
/// reported them. Never holds the secret key.
@immutable
class HostKeyConnectionState {
  const HostKeyConnectionState({
    required this.connections,
    this.running,
    this.error,
  });

  /// Newest first, disconnected ones included.
  final List<OrganizerKeyConnection> connections;

  /// The command on its way; another waits until it is done.
  final HostKeyConnectionCommand? running;

  /// The last command failed; [connections] are the ones before it.
  final Object? error;

  /// The connections that can take, or be repaired to take, payments.
  List<OrganizerKeyConnection> get live => [
    for (final connection in connections)
      if (connection.live) connection,
  ];

  bool get ready => live.any((connection) => connection.ready);

  /// Nothing live takes payments and a saved key needs replacing.
  bool get needsNewKey =>
      !ready && live.any((connection) => connection.needsAttention);
}

@riverpod
class HostKeyConnectionController extends _$HostKeyConnectionController {
  final _commands = WritesInTurn<void>();

  @override
  Future<HostKeyConnectionState> build(
    String organizerId,
    OrganizerKeyPaymentProvider provider,
  ) async => HostKeyConnectionState(
    connections: await ref
        .read(organizerKeyConnectionRepositoryProvider)
        .list(provider: provider, organizerId: organizerId),
  );

  OrganizerKeyConnectionRepository get _repository =>
      ref.read(organizerKeyConnectionRepositoryProvider);

  Future<void> refresh() => _run(
    HostKeyConnectionCommand.refresh,
    null,
    () => _repository.list(provider: provider, organizerId: organizerId),
  );

  /// Sends [secretKey] once. The key is not kept here or in the state, so a
  /// rejected key has to be pasted again.
  Future<void> connect(String secretKey) {
    final key = secretKey.trim();
    if (key.isEmpty) return Future.value();
    return _run(
      HostKeyConnectionCommand.connect,
      key,
      () => _repository.connect(
        provider: provider,
        organizerId: organizerId,
        secretKey: key,
      ),
    );
  }

  Future<void> check(String connectionId) => _run(
    HostKeyConnectionCommand.check,
    connectionId,
    () => _repository.check(
      provider: provider,
      organizerId: organizerId,
      connectionId: connectionId,
    ),
  );

  Future<void> disconnect(String connectionId) => _run(
    HostKeyConnectionCommand.disconnect,
    connectionId,
    () => _repository.disconnect(
      provider: provider,
      organizerId: organizerId,
      connectionId: connectionId,
    ),
  );

  /// One command at a time: another waits for it, also when the page closes
  /// meanwhile. [what] is the key or the connection it is about.
  Future<void> _run(
    HostKeyConnectionCommand running,
    String? what,
    Future<List<OrganizerKeyConnection>> Function() command,
  ) {
    final open = ref.keepAlive();
    return _commands
        .run(() => _runNow(running, command), action: (running, what))
        .whenComplete(open.close);
  }

  Future<void> _runNow(
    HostKeyConnectionCommand running,
    Future<List<OrganizerKeyConnection>> Function() command,
  ) async {
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(
      HostKeyConnectionState(
        connections: current.connections,
        running: running,
        // Only the button that sent a new read shows it, so what failed stays
        // until the answer is in.
        error: running == HostKeyConnectionCommand.refresh
            ? current.error
            : null,
      ),
    );
    try {
      final connections = await command();
      if (!ref.mounted) return;
      state = AsyncData(HostKeyConnectionState(connections: connections));
    } catch (error) {
      if (!ref.mounted) return;
      state = AsyncData(
        HostKeyConnectionState(connections: current.connections, error: error),
      );
    }
  }
}
