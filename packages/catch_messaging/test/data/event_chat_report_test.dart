import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers like a server that knows [reasons] and fails with [failure] first.
class _Functions extends Fake implements FirebaseFunctions {
  _Functions({this.reasons, this.failure});

  final Set<String>? reasons;
  final String? failure;
  final sent = <Map<Object?, Object?>>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable(_answer);

  Object? _answer(Map<Object?, Object?> data) {
    sent.add(data);
    if (failure case final code?) {
      throw FirebaseFunctionsException(code: code, message: 'No.');
    }
    if (reasons?.contains(data['reasonCode']) == false) {
      throw FirebaseFunctionsException(
        code: 'invalid-argument',
        message: 'Invalid request.',
      );
    }
    return const <Object?, Object?>{};
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this._answer);

  final Object? Function(Map<Object?, Object?> data) _answer;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result<T>(_answer(parameters as Map<Object?, Object?>) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);
  @override
  final T data;
}

Future<void> _report(_Functions functions, String reason) =>
    EventChatRepository(functions).actOnMessage(
      'person',
      'event',
      'message',
      EventChatSafetyAction.report,
      reason,
      'request',
    );

void main() {
  const earlier = {'harassment', 'spam', 'inappropriate', 'other'};

  test('a server with the one list gets the reason that was picked', () async {
    final functions = _Functions();
    await _report(functions, 'stalking');
    expect(functions.sent.map((data) => data['reasonCode']), ['stalking']);
  });

  test('an earlier server still gets the report, as the same one', () async {
    for (final (picked, sent) in [
      ('stalking', 'harassment'),
      ('inappropriate_content', 'inappropriate'),
      ('fraud', 'spam'),
      ('minor', 'other'),
    ]) {
      final functions = _Functions(reasons: earlier);
      await _report(functions, picked);
      expect(functions.sent.map((data) => data['reasonCode']), [picked, sent]);
      expect(functions.sent.map((data) => data['requestId']).toSet(), {
        'request',
      });
    }
  });

  test('any other failure is not sent again under another reason', () async {
    final lost = _Functions(failure: 'unavailable');
    await expectLater(_report(lost, 'stalking'), throwsException);
    expect(lost.sent, hasLength(1));

    final refused = _Functions(failure: 'invalid-argument');
    await expectLater(_report(refused, 'other'), throwsException);
    expect(refused.sent, hasLength(1));
  });
}
