import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _signedOut = BackendOperationException(
  code: 'session-changed',
  message: 'Your sign-in changed.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'save',
    resource: 'test',
  ),
);

void main() {
  late StreamController<String?> auth;
  late ProviderContainer container;
  late LiveWrite<String, String> write;
  late List<String> told;
  late Provider<Object?> owner;

  setUp(() async {
    auth = StreamController<String?>.broadcast(sync: true);
    told = [];
    write = LiveWrite(
      sessionChanged: _signedOut,
      onHeld: (_) => told.add('held'),
      onSettled: (_) => told.add('settled'),
    );
    owner = Provider.autoDispose((ref) => write.bind(ref));
    container = ProviderContainer(
      overrides: [uidProvider.overrideWith((_) => auth.stream)],
    );
    addTearDown(() async {
      container.dispose();
      await auth.close();
    });
    container.listen(owner, (_, _) {});
    auth.add('host-1');
    await container.pump();
    expect(container.read(owner), isNull);
  });

  AuthenticatedSession account() =>
      container.read(authenticatedSessionProvider).requireValue;

  Future<String> run(
    Future<String> Function() send, {
    void Function()? started,
  }) => write.run(
    account(),
    'change',
    send: send,
    check: (_) {},
    started: () {
      told.add('started');
      started?.call();
    },
    saved: (result) => told.add('saved $result'),
    failed: (_, {required refused}) =>
        told.add(refused ? 'refused' : 'unknown'),
  );

  test('a sign-out between the tap and the request sends nothing', () async {
    var sent = false;
    final result = run(() async {
      sent = true;
      return 'done';
    }, started: () => auth.add(null));
    await expectLater(result, throwsA(same(_signedOut)));
    expect(sent, isFalse);
    expect(told, ['held', 'started']);
    expect(write.isBusy, isFalse);
  });

  for (final failed in [false, true]) {
    test(
      'a sign-out drops a ${failed ? 'failed' : 'saved'} request on its way',
      () async {
        final answer = Completer<String>();
        final result = run(() => answer.future);
        final failure = expectLater(result, throwsA(same(_signedOut)));
        auth
          ..add(null)
          ..add('host-1');
        await container.pump();
        if (failed) {
          answer.completeError(
            const NetworkException('unavailable', 'Offline'),
          );
        } else {
          answer.complete('done');
        }
        await failure;
        expect(told, ['held', 'started']);
        expect(write.isBusy, isFalse);
      },
    );
  }

  test('only a refusal settles a failed request', () async {
    await expectLater(
      run(() async => throw const NetworkException('unavailable', 'Offline')),
      throwsA(isA<NetworkException>()),
    );
    expect(write.pending, 'change');
    expect(write.running, isNull);
    await expectLater(run(() async => throw _signedOut), throwsA(_signedOut));
    expect(write.isBusy, isFalse);
    expect(told, [
      'held',
      'started',
      'unknown',
      'started',
      'settled',
      'refused',
    ]);
  });
}
