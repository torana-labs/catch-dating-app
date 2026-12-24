import 'dart:async';
import 'dart:convert';

import 'package:catch_test_support/practice_backend/practice_backend.dart';
import 'package:cloud_firestore/cloud_firestore.dart'
    show FieldValue, FirebaseFirestore;
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
// ignore: implementation_imports, the sentinels have no public name.
import 'package:cloud_firestore_platform_interface/src/method_channel/method_channel_field_value.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';

/// Points `FirebaseFirestore.instance` at [backend], so the app's own reads
/// and writes pass through firestore.rules and firestore.indexes.json.
Future<FirebaseFirestore> usePracticeFirestore(PracticeBackend backend) async {
  setupFirebaseCoreMocks();
  await Firebase.initializeApp();
  // Settles on the real kind before a fake database brings its own.
  FieldValue.serverTimestamp();
  FirebaseFirestorePlatform.instance = PracticeFirestore(backend);
  return FirebaseFirestore.instance;
}

class PracticeFirestore extends FirebaseFirestorePlatform {
  PracticeFirestore(this.backend, {super.appInstance});

  final PracticeBackend backend;

  /// Signing out closes the database and empties what the phone kept of it.
  @override
  Future<void> terminate() async {}

  @override
  Future<void> clearPersistence() async {}

  @override
  FirebaseFirestorePlatform delegateFor({
    required FirebaseApp app,
    required String databaseId,
  }) => PracticeFirestore(backend, appInstance: app);

  @override
  Settings settings = const Settings();

  @override
  CollectionReferencePlatform collection(String collectionPath) =>
      _Collection(this, collectionPath);

  @override
  QueryPlatform collectionGroup(String collectionPath) =>
      _Query(this, collectionPath, group: true);

  @override
  DocumentReferencePlatform doc(String documentPath) =>
      _Document(this, documentPath);

  @override
  WriteBatchPlatform batch() => _Batch(this);

  @override
  Future<T?> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final transaction = _Transaction(this);
    final result = await transactionHandler(transaction);
    await commit(transaction.writes);
    return result;
  }

  Future<Map<String, Object?>> ask(
    String door,
    String name,
    Map<String, Object?> body,
  ) async {
    final got = await backend.ask(door, name, body);
    final error = got['error'] as Map?;
    if (error != null) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: '${error['code']}',
        message: '${error['message']}',
      );
    }
    return got;
  }

  Future<DocumentSnapshotPlatform> read(String path) async {
    final got = await ask('get', 'read ${_kind(path)}', {'path': path});
    final document = got['document'] as Map?;
    return snapshot(path, document?['fields'] as Map?);
  }

  DocumentSnapshotPlatform snapshot(String path, Map? fields) =>
      DocumentSnapshotPlatform(
        this,
        path,
        fields == null ? null : _map(fields),
        InternalSnapshotMetadata(hasPendingWrites: false, isFromCache: false),
      );

  Future<void> commit(List<Map<String, Object?>> writes) async {
    if (writes.isEmpty) return;
    final first = writes.first;
    final path =
        (first['update'] as Map?)?['name'] ?? first['delete'] ?? 'nothing';
    await ask('commit', 'write ${_kind('$path')}', {'writes': writes});
  }

  Map<String?, Object?> _map(Map fields) => {
    for (final entry in fields.entries)
      entry.key as String: decode(entry.value as Map),
  };

  Object? decode(Map value) {
    final MapEntry(key: kind, value: held) = value.entries.first;
    return switch (kind) {
      'nullValue' => null,
      'integerValue' => int.parse('$held'),
      'doubleValue' => held is num ? held.toDouble() : double.parse('$held'),
      'timestampValue' => Timestamp.fromDate(DateTime.parse('$held')),
      'bytesValue' => Blob(base64Decode('$held')),
      'referenceValue' => doc('$held'.substring(backend.documents.length + 1)),
      'geoPointValue' => GeoPoint(
        ((held as Map)['latitude'] as num? ?? 0).toDouble(),
        (held['longitude'] as num? ?? 0).toDouble(),
      ),
      'arrayValue' => [
        for (final item in (held as Map)['values'] as List? ?? const [])
          decode(item as Map),
      ],
      'mapValue' => _map((held as Map)['fields'] as Map? ?? const {}),
      _ => held,
    };
  }

  Map<String, Object?> encode(Object? value) => switch (value) {
    null => {'nullValue': null},
    final bool it => {'booleanValue': it},
    final int it => {'integerValue': '$it'},
    final double it => {'doubleValue': it},
    final String it => {'stringValue': it},
    final DateTime it => {'timestampValue': it.toUtc().toIso8601String()},
    final Timestamp it => {
      'timestampValue': it.toDate().toUtc().toIso8601String(),
    },
    final Blob it => {'bytesValue': base64Encode(it.bytes)},
    final GeoPoint it => {
      'geoPointValue': {'latitude': it.latitude, 'longitude': it.longitude},
    },
    final DocumentReferencePlatform it => {
      'referenceValue': '${backend.documents}/${it.path}',
    },
    final Iterable<Object?> it => {
      'arrayValue': {
        'values': [for (final item in it) encode(item)],
      },
    },
    final Map<Object?, Object?> it => {
      'mapValue': {
        'fields': {
          for (final entry in it.entries) '${entry.key}': encode(entry.value),
        },
      },
    },
    _ => throw ArgumentError('Firestore cannot hold a ${value.runtimeType}.'),
  };

  /// One write in the form the database takes: fields, and what the server
  /// works out itself.
  Map<String, Object?> write(
    String path,
    Map<List<String>, Object?> changes, {
    required bool replaces,
    bool mustExist = false,
  }) {
    final fields = <String, Object?>{};
    final mask = <String>[];
    final transforms = <Map<String, Object?>>[];
    void add(List<String> at, Object? value) {
      final name = at.map(_fieldName).join('.');
      if (value is FieldValuePlatform) {
        final sentinel =
            FieldValuePlatform.getDelegate(value) as MethodChannelFieldValue;
        if (sentinel.type == FieldValueType.delete) {
          mask.add(name);
          return;
        }
        transforms.add({
          'fieldPath': name,
          ...switch (sentinel.type) {
            FieldValueType.serverTimestamp => {
              'setToServerValue': 'REQUEST_TIME',
            },
            FieldValueType.arrayUnion => {
              'appendMissingElements': encode(sentinel.value)['arrayValue'],
            },
            FieldValueType.arrayRemove => {
              'removeAllFromArray': encode(sentinel.value)['arrayValue'],
            },
            _ => {'increment': encode(sentinel.value)},
          },
        });
        return;
      }
      if (value is Map && value.values.any(_holdsSentinel)) {
        for (final entry in value.entries) {
          add([...at, '${entry.key}'], entry.value);
        }
        return;
      }
      mask.add(name);
      var into = fields;
      for (final part in at.take(at.length - 1)) {
        final held = into.putIfAbsent(
          part,
          () => {
            'mapValue': {'fields': <String, Object?>{}},
          },
        );
        into = (((held! as Map)['mapValue'] as Map)['fields'] as Map)
            .cast<String, Object?>();
      }
      into[at.last] = encode(value);
    }

    changes.forEach(add);
    return {
      'update': {'name': path, 'fields': fields},
      if (!replaces) 'updateMask': {'fieldPaths': mask},
      if (transforms.isNotEmpty) 'updateTransforms': transforms,
      if (mustExist) 'currentDocument': {'exists': true},
    };
  }

  Map<String, Object?> set(
    String path,
    Map<String, dynamic> data,
    SetOptions? options,
  ) => write(path, {
    for (final entry in data.entries) [entry.key]: entry.value,
  }, replaces: !(options?.merge ?? false) && options?.mergeFields == null);

  Map<String, Object?> update(String path, Map<FieldPath, dynamic> data) =>
      write(
        path,
        {for (final entry in data.entries) entry.key.components: entry.value},
        replaces: false,
        mustExist: true,
      );
}

bool _holdsSentinel(Object? value) =>
    value is FieldValuePlatform ||
    value is Map && value.values.any(_holdsSentinel);

final _plainName = RegExp(r'^[A-Za-z_][A-Za-z_0-9]*$');
String _fieldName(String part) => _plainName.hasMatch(part)
    ? part
    : '`${part.replaceAll(r'\', r'\\').replaceAll('`', r'\`')}`';

/// A path without its ids: `events/a/guests/b` is `events/guests`.
String _kind(String path) => [
  for (final (at, part) in path.split('/').indexed)
    if (at.isEven) part,
].join('/');

String _parentOf(String path) =>
    path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';

/// Answers when listened to, and again when a record [concerns] says it shows
/// has changed.
Stream<T> _listen<T>(
  PracticeBackend backend,
  Future<T> Function() read, {
  required bool Function(String path) concerns,
}) {
  // Stays open after its first answer, as a listener does.
  // ignore: close_sinks
  late final StreamController<T> controller;
  StreamSubscription<Set<String>>? changes;
  void answer() => read().then(
    (value) {
      if (controller.hasListener) controller.add(value);
    },
    onError: (Object error, StackTrace stack) {
      if (controller.hasListener) controller.addError(error, stack);
    },
  );
  controller = StreamController<T>.broadcast(
    onListen: () {
      answer();
      changes = backend.wrote.listen((paths) {
        if (paths.any(concerns)) answer();
      });
    },
    onCancel: () => changes?.cancel(),
  );
  return controller.stream;
}

class _Document extends DocumentReferencePlatform {
  _Document(this.owner, String path) : super(owner, path);

  final PracticeFirestore owner;

  @override
  Future<DocumentSnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) => owner.read(path);

  @override
  Stream<DocumentSnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    ServerTimestampBehavior serverTimestampBehavior =
        ServerTimestampBehavior.none,
    required ListenSource listenSource,
  }) => _listen(owner.backend, get, concerns: (changed) => changed == path);

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) =>
      owner.commit([owner.set(path, data, options)]);

  @override
  Future<void> update(Map<FieldPath, dynamic> data) =>
      owner.commit([owner.update(path, data)]);

  @override
  Future<void> delete() => owner.commit([
    {'delete': path},
  ]);
}

class _Collection extends _Query implements CollectionReferencePlatform {
  _Collection(super.owner, super.path);

  @override
  String get id => path.split('/').last;

  @override
  DocumentReferencePlatform? get parent {
    final above = _parentOf(path);
    return above.isEmpty ? null : owner.doc(above);
  }

  @override
  DocumentReferencePlatform doc([String? path]) => owner.doc(
    '${this.path}/${path ?? 'made${DateTime.now().microsecondsSinceEpoch}'}',
  );
}

class _Query extends QueryPlatform {
  _Query(
    this.owner,
    this.path, {
    this.group = false,
    Map<String, dynamic>? with_,
  }) : super(
         owner,
         with_ ??
             const {'where': <List<dynamic>>[], 'orderBy': <List<dynamic>>[]},
       );

  final PracticeFirestore owner;
  final String path;
  final bool group;

  @override
  bool get isCollectionGroupQuery => group;

  _Query _and(Map<String, dynamic> more) =>
      _Query(owner, path, group: group, with_: {...parameters, ...more});

  @override
  QueryPlatform where(List<List<dynamic>> conditions) =>
      _and({'where': conditions});
  @override
  QueryPlatform whereFilter(FilterPlatformInterface filter) =>
      _and({'filters': filter.toJson()});
  @override
  QueryPlatform orderBy(Iterable<List<dynamic>> orders) =>
      _and({'orderBy': orders});
  @override
  QueryPlatform limit(int limit) => _and({'limit': limit});
  @override
  QueryPlatform limitToLast(int limit) => _and({'limitToLast': limit});
  @override
  QueryPlatform startAfterDocument(
    List<dynamic> orders,
    List<dynamic> values,
  ) => _and({'orderBy': orders, 'startAfter': values});
  @override
  QueryPlatform startAtDocument(
    Iterable<dynamic> orders,
    Iterable<dynamic> values,
  ) => _and({'orderBy': orders, 'startAt': values});
  @override
  QueryPlatform startAfter(Iterable<dynamic> fields) =>
      _and({'startAfter': fields});
  @override
  QueryPlatform startAt(Iterable<dynamic> fields) => _and({'startAt': fields});
  @override
  QueryPlatform endAt(Iterable<dynamic> fields) => _and({'endAt': fields});
  @override
  QueryPlatform endBefore(Iterable<dynamic> fields) =>
      _and({'endBefore': fields});

  static const _operators = {
    '==': 'EQUAL',
    '!=': 'NOT_EQUAL',
    '<': 'LESS_THAN',
    '<=': 'LESS_THAN_OR_EQUAL',
    '>': 'GREATER_THAN',
    '>=': 'GREATER_THAN_OR_EQUAL',
    'array-contains': 'ARRAY_CONTAINS',
    'array-contains-any': 'ARRAY_CONTAINS_ANY',
    'in': 'IN',
    'not-in': 'NOT_IN',
  };

  static bool _isId(Object? field) => field == FieldPathType.documentId;

  static Map<String, Object?> _field(Object? field) => {
    'fieldPath': switch (field) {
      final FieldPath path => path.components.map(_fieldName).join('.'),
      FieldPathType.documentId => '__name__',
      _ => '$field',
    },
  };

  Map<String, Object?> _value(Object? field, Object? value) {
    if (_isId(field) && value is String) {
      final at = value.contains('/') ? value : '$path/$value';
      return {'referenceValue': '${owner.backend.documents}/$at'};
    }
    if (_isId(field) && value is Iterable) {
      return {
        'arrayValue': {
          'values': [for (final item in value) _value(field, item)],
        },
      };
    }
    return owner.encode(value);
  }

  Map<String, Object?> _condition(Object? field, Object? op, Object? value) =>
      value == null
      ? {
          'unaryFilter': {
            'field': _field(field),
            'op': op == '==' ? 'IS_NULL' : 'IS_NOT_NULL',
          },
        }
      : {
          'fieldFilter': {
            'field': _field(field),
            'op': _operators[op],
            'value': _value(field, value),
          },
        };

  Map<String, Object?> _filter(Map filter) => filter['queries'] == null
      ? _condition(filter['fieldPath'], filter['op'], filter['value'])
      : {
          'compositeFilter': {
            'op': filter['op'],
            'filters': [
              for (final part in filter['queries'] as Iterable)
                _filter(part as Map),
            ],
          },
        };

  Map<String, Object?> get _structured {
    final filters = [
      for (final [field, op, value]
          in (parameters['where'] as Iterable? ?? const []).cast<List>())
        _condition(field, op, value),
      if (parameters['filters'] case final Map filter) _filter(filter),
    ];
    final last = parameters['limitToLast'] as int?;
    final orders = [
      for (final order in (parameters['orderBy'] as Iterable? ?? const []))
        order as List,
    ];
    Map<String, Object?>? cursor(String name, {required bool before}) {
      final values = parameters[name] as Iterable?;
      if (values == null) return null;
      return {
        'before': before,
        'values': [
          for (final (at, value) in values.indexed)
            _value(at < orders.length ? orders[at].first : null, value),
        ],
      };
    }

    return {
      'from': [
        {
          'collectionId': path.split('/').last,
          if (group) 'allDescendants': true,
        },
      ],
      if (filters.length == 1) 'where': filters.single,
      if (filters.length > 1)
        'where': {
          'compositeFilter': {'op': 'AND', 'filters': filters},
        },
      if (orders.isNotEmpty)
        'orderBy': [
          for (final order in orders)
            {
              'field': _field(order.first),
              'direction': (order[1] as bool) == (last == null)
                  ? 'DESCENDING'
                  : 'ASCENDING',
            },
        ],
      'startAt':
          ?cursor('startAt', before: true) ??
          cursor('startAfter', before: false),
      'endAt':
          ?cursor('endAt', before: false) ?? cursor('endBefore', before: true),
      'limit': ?last ?? parameters['limit'],
    };
  }

  @override
  Future<QuerySnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async {
    final got = await owner.ask('query', 'list ${_kind(path)}', {
      'parent': _parentOf(path),
      'structuredQuery': _structured,
    });
    var rows = (got['documents']! as List).cast<Map>();
    if (parameters['limitToLast'] != null) rows = rows.reversed.toList();
    final docs = [
      for (final row in rows)
        owner.snapshot(row['path'] as String, row['fields'] as Map),
    ];
    return QuerySnapshotPlatform(docs, [
      for (final (at, doc) in docs.indexed)
        DocumentChangePlatform(DocumentChangeType.added, -1, at, doc),
    ], SnapshotMetadataPlatform(false, false));
  }

  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    ServerTimestampBehavior serverTimestampBehavior =
        ServerTimestampBehavior.none,
    required ListenSource listenSource,
  }) => _listen(
    owner.backend,
    get,
    concerns: (changed) => group
        ? _parentOf(changed).split('/').last == path.split('/').last
        : _parentOf(changed) == path,
  );

  @override
  AggregateQueryPlatform count() => _Aggregate(this, const []);

  @override
  AggregateQueryPlatform aggregate(
    AggregateField first, [
    AggregateField? second,
    AggregateField? third,
    AggregateField? fourth,
    AggregateField? fifth,
    AggregateField? sixth,
    AggregateField? seventh,
    AggregateField? eighth,
    AggregateField? ninth,
    AggregateField? tenth,
    AggregateField? eleventh,
    AggregateField? twelfth,
    AggregateField? thirteenth,
    AggregateField? fourteenth,
    AggregateField? fifteenth,
    AggregateField? sixteenth,
    AggregateField? seventeenth,
    AggregateField? eighteenth,
    AggregateField? nineteenth,
    AggregateField? twentieth,
    AggregateField? twentyFirst,
    AggregateField? twentySecond,
    AggregateField? twentyThird,
    AggregateField? twentyFourth,
    AggregateField? twentyFifth,
    AggregateField? twentySixth,
    AggregateField? twentySeventh,
    AggregateField? twentyEighth,
    AggregateField? twentyNinth,
    AggregateField? thirtieth,
  ]) => _Aggregate(this, [
    first,
    ?second,
    ?third,
    ?fourth,
    ?fifth,
    ?sixth,
    ?seventh,
    ?eighth,
    ?ninth,
    ?tenth,
  ]);
}

class _Aggregate extends AggregateQueryPlatform {
  _Aggregate(super.query, this.fields);

  final List<AggregateField> fields;

  @override
  Future<AggregateQuerySnapshotPlatform> get({
    required AggregateSource source,
  }) async {
    final rows = (await query.get()).docs;
    return AggregateQuerySnapshotPlatform(
      count: rows.length,
      sum: [
        for (final total in fields.whereType<sum>())
          AggregateQueryResponse(
            type: AggregateType.sum,
            field: total.field,
            value: rows.fold<double>(
              0,
              (so, row) => so + (row.get(total.field) as num? ?? 0),
            ),
          ),
      ],
      average: const [],
    );
  }
}

class _Batch extends WriteBatchPlatform {
  _Batch(this.owner);

  final PracticeFirestore owner;
  final _writes = <Map<String, Object?>>[];

  @override
  Future<void> commit() => owner.commit(_writes);
  @override
  void delete(String documentPath) => _writes.add({'delete': documentPath});
  @override
  void set(
    String documentPath,
    Map<String, dynamic> data, [
    SetOptions? options,
  ]) => _writes.add(owner.set(documentPath, data, options));
  @override
  void update(String documentPath, Map<FieldPath, dynamic> data) =>
      _writes.add(owner.update(documentPath, data));
}

class _Transaction extends TransactionPlatform {
  _Transaction(this.owner);

  final PracticeFirestore owner;
  final writes = <Map<String, Object?>>[];

  @override
  Future<DocumentSnapshotPlatform> get(String documentPath) =>
      owner.read(documentPath);
  @override
  TransactionPlatform delete(String documentPath) {
    writes.add({'delete': documentPath});
    return this;
  }

  @override
  TransactionPlatform update(
    String documentPath,
    Map<FieldPath, dynamic> data,
  ) {
    writes.add(owner.update(documentPath, data));
    return this;
  }

  @override
  TransactionPlatform set(
    String documentPath,
    Map<String, dynamic> data, [
    SetOptions? options,
  ]) {
    writes.add(owner.set(documentPath, data, options));
    return this;
  }
}
