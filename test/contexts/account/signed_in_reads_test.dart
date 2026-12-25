import 'dart:async';

import 'package:catch_account/account.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _stream = StreamProvider<String>(
  (ref) => ref.watchSignedIn('see this', Stream.value),
  retry: (_, _) => null,
);
final _future = FutureProvider<String>(
  (ref) => ref.readSignedIn('see this', Future.value),
  retry: (_, _) => null,
);
final _now = Provider<String? Function()>((ref) => ref.readSignedInUid);

void main() {
  late StreamController<String?> signIn;
  late ProviderContainer container;

  setUp(() {
    signIn = StreamController<String?>();
    container = ProviderContainer(
      overrides: [uidProvider.overrideWith((ref) => signIn.stream)],
      retry: (_, _) => null,
    );
    addTearDown(signIn.close);
    addTearDown(container.dispose);
    container
      ..listen(_stream, (_, _) {})
      ..listen(_future, (_, _) {})
      ..listen(uidProvider, (_, _) {});
  });

  List<AsyncValue<String>> both() => [
    container.read(_stream),
    container.read(_future),
  ];

  test('stays loading while sign-in loads, never "sign in"', () async {
    await pumpEventQueue();
    expect(both(), everyElement(isA<AsyncLoading<String>>()));
    expect(container.read(_now)(), isNull);
  });

  test('reads for the account, and again for the next one', () async {
    signIn.add('asha');
    await pumpEventQueue();
    expect([for (final read in both()) read.value], ['asha', 'asha']);

    signIn.add('rhea');
    await pumpEventQueue();
    expect([for (final read in both()) read.value], ['rhea', 'rhea']);
    expect(container.read(_now)(), 'rhea');
  });

  test('says to sign in only when nobody is', () async {
    signIn.add(null);
    await pumpEventQueue();
    expect([
      for (final read in both()) read.error,
    ], everyElement(isA<SignInRequiredException>()));
  });

  test(
    'a failed sign-in keeps its own error, and drops the last account',
    () async {
      signIn.add('asha');
      await pumpEventQueue();
      signIn.addError(const NetworkException('offline', 'No connection.'));
      await pumpEventQueue();
      expect([
        for (final read in both()) read.error,
      ], everyElement(isA<NetworkException>()));
      expect(container.read(_now)(), isNull);
    },
  );
}
