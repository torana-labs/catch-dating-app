import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a call sends its payload and reads the answer', () async {
    final server = _Server(answer: {'id': 'event-1'});
    final id = await server.callServer(
      'createEvent',
      payload: {'name': 'Quiz'},
      action: 'create event',
      parse: (data) => (data! as Map)['id'] as String,
    );
    expect(id, 'event-1');
    final (name, payload) = server.calls.single;
    expect(name, 'createEvent');
    expect(payload, {'name': 'Quiz'});
  });

  test('a failure names what was tried, on what', () async {
    final failure = FirebaseFunctionsException(
      message: 'down',
      code: 'unavailable',
    );
    Future<BackendErrorContext?> contextOf(Future<void> call) async {
      try {
        await call;
      } on AppException catch (error) {
        return error.context;
      }
      return null;
    }

    final told = await contextOf(
      _Server(
        failure: failure,
      ).tellServer('cancelEvent', action: 'cancel event', resource: 'events'),
    );
    expect(told?.service, BackendService.functions);
    expect((told?.action, told?.resource), ('cancel event', 'events'));

    final unread = await contextOf(
      _Server().callServer(
        'createEvent',
        action: 'create event',
        parse: (_) => throw const FormatException('no id'),
      ),
    );
    expect((unread?.action, unread?.resource), ('create event', 'createEvent'));
  });
}

final class _Server extends Fake implements FirebaseFunctions {
  _Server({this.answer, this.failure});

  final Object? answer;
  final Exception? failure;
  final calls = <(String, Object?)>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable(this, name);
}

final class _Callable extends Fake implements HttpsCallable {
  _Callable(this.server, this.name);

  final _Server server;
  final String name;

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) async {
    server.calls.add((name, parameters));
    if (server.failure case final failure?) throw failure;
    return _Result<T>(server.answer as T);
  }
}

final class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
