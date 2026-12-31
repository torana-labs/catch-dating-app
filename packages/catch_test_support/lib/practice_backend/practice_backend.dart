import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:catch_test_support/repo_file.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Something the app asked the backend for.
typedef PracticeRequest = ({
  String door,
  String name,
  Object? sent,
  String kind,
  String why,
});

/// The real Functions, rules and indexes over the practice world, for an app
/// under test. `functions/test/screens/server.cjs` answers. Every write is
/// undone when its call ends, so a test may press anything.
///
/// See docs/testing/screen_sweep.md.
class PracticeBackend {
  PracticeBackend._(this._process, this._client, this._ready);

  /// Set by whoever started the Firestore emulator.
  static String? get emulatorHost =>
      Platform.environment['FIRESTORE_EMULATOR_HOST'];

  final Process _process;
  final HttpClient _client;
  final Map<String, Object?> _ready;

  String get uid => _ready['uid']! as String;
  String get phone => _ready['phone']! as String;

  /// Where the database keeps its documents, for values that name one.
  String get documents => _ready['documents']! as String;

  /// The id of the practice record a route parameter such as `eventId` names.
  String? idFor(String parameter) =>
      (_ready['ids']! as Map)[parameter] as String?;

  /// What the app has asked for since the last [forget].
  final requests = <PracticeRequest>[];

  /// Requests on their way, by [PracticeRequest.name].
  final waiting = <String>[];
  int get open => waiting.length;

  /// The request being made to fail, by [PracticeRequest.name].
  String? failing;

  void forget() => requests.clear();

  final _wrote = StreamController<Set<String>>.broadcast(sync: true);
  var _changed = false;

  /// The records each call or write changed, as listeners would hear of them.
  Stream<Set<String>> get wrote => _wrote.stream;

  /// Whether the app changed anything since the last [undo].
  bool get changed => _changed;

  /// Puts back everything the app changed.
  Future<void> undo() async {
    if (!_changed) return;
    _changed = false;
    await ask('undo', 'undo', const {});
    requests.removeWhere((request) => request.name == 'undo');
  }

  /// Starts the backend, signed in as [person]. Call from `setUpAll`.
  static Future<PracticeBackend> start({
    required String shard,
    String person = 'owner',
  }) async {
    // The test binding answers every HTTP request with 400; this one is real.
    final mocked = HttpOverrides.current;
    HttpOverrides.global = null;
    final client = HttpClient();
    HttpOverrides.global = mocked;
    final process = await Process.start('node', [
      repoFile('functions/test/screens/server.cjs').absolute.path,
      '--shard=$shard',
      '--person=$person',
    ]);
    final errors = StringBuffer();
    process.stderr.transform(utf8.decoder).listen(errors.write);
    final ready = Completer<Map<String, Object?>>();
    process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            if (!ready.isCompleted && line.startsWith('{"origin"')) {
              ready.complete((jsonDecode(line) as Map).cast());
            }
          },
          onDone: () {
            if (!ready.isCompleted) {
              ready.completeError(
                StateError('The practice backend did not start.\n$errors'),
              );
            }
          },
        );
    return PracticeBackend._(process, client, await ready.future);
  }

  Future<void> stop() async {
    _client.close(force: true);
    await _process.stdin.close();
    await _process.exitCode;
  }

  /// Asks one door of the server. The network runs outside the test's fake
  /// clock; the answer comes back inside it.
  Future<Map<String, Object?>> ask(
    String door,
    String name,
    Map<String, Object?> body,
  ) async {
    waiting.add(name);
    try {
      if (failing == name) {
        requests.add((
          door: door,
          name: name,
          sent: null,
          kind: 'failed',
          why: '',
        ));
        return {
          'error': {
            'code': 'unavailable',
            'status': 'UNAVAILABLE',
            'message': 'Sample outage.',
          },
        };
      }
      final answer = Completer<Map<String, Object?>>();
      final sending = jsonEncode(body);
      final sent = Zone.root.run(() async {
        try {
          final request = await _client.postUrl(
            Uri.parse('${_ready['origin']}/$door'),
          );
          request.write(sending);
          final response = await request.close();
          final text = await utf8.decodeStream(response);
          answer.complete((jsonDecode(text) as Map).cast());
        } catch (error, stack) {
          answer.completeError(error, stack);
        }
      });
      unawaited(sent);
      final got = await answer.future;
      final error = got['error'] as Map?;
      requests.add((
        door: door,
        name: name,
        sent:
            body['data'] ??
            body['structuredQuery'] ??
            body['path'] ??
            body['writes'],
        kind: got['kind'] as String? ?? (error == null ? 'ok' : 'refused'),
        why:
            got['why'] as String? ??
            (error == null ? '' : '${error['code']}: ${error['message']}'),
      ));
      if (got['wrote'] case final List<Object?> paths when paths.isNotEmpty) {
        _changed = true;
        _wrote.add(paths.cast<String>().toSet());
      }
      return got;
    } finally {
      waiting.remove(name);
    }
  }

  late final FirebaseFunctions functions = _PracticeFunctions(this);
}

class _PracticeFunctions extends Fake implements FirebaseFunctions {
  _PracticeFunctions(this.backend);

  final PracticeBackend backend;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _PracticeCallable(backend, name);
}

class _PracticeCallable extends Fake implements HttpsCallable {
  _PracticeCallable(this.backend, this.name);

  final PracticeBackend backend;
  final String name;

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) async {
    final got = await backend.ask('call', name, {
      'name': name,
      'data': parameters,
    });
    final error = got['error'] as Map?;
    if (error != null) {
      throw FirebaseFunctionsException(
        code: '${error['status'] ?? error['code']}'.toLowerCase().replaceAll(
          '_',
          '-',
        ),
        message: '${error['message']}',
        details: error['details'],
      );
    }
    final result = got['result'];
    // The plugins answer with loosely typed maps; so does this.
    final data = result is Map
        ? <String, dynamic>{
            for (final entry in result.entries)
              entry.key as String: _asFromPlugin(entry.value),
          }
        : _asFromPlugin(result);
    return _PracticeResult<T>(data as T);
  }
}

Object? _asFromPlugin(Object? value) => switch (value) {
  final Map<Object?, Object?> map => <Object?, Object?>{
    for (final entry in map.entries) entry.key: _asFromPlugin(entry.value),
  },
  final List<Object?> list => <Object?>[
    for (final item in list) _asFromPlugin(item),
  ],
  _ => value,
};

@immutable
class _PracticeResult<T> extends Fake implements HttpsCallableResult<T> {
  _PracticeResult(this.data);

  @override
  final T data;
}
