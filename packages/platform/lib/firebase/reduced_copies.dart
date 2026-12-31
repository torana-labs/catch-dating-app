import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Rules allow or refuse a whole record; they cannot hide one field. So a
/// record with a guest's contact details or money has reduced copies of the
/// same shape, which the server keeps (functions/src/surfaces/host/
/// hostReadModels/reducedCopies.ts). A host the owner has not given the full
/// record to is refused it and reads the copy instead, so screens never ask
/// what the host may see.
enum ReducedLevel {
  /// What the guest paid is gone.
  withoutMoney,

  /// Phone numbers, emails and money are gone.
  namesOnly;

  String pathOf(String collection) => 'hostReducedCopies/$name/$collection';
}

/// Listens to the full records of [collection] or, for a reader the rules
/// refuse them, the first of [levels] they allow. [read] is given the path of
/// the collection to listen to.
Stream<T> watchFullOrReduced<T>({
  required String collection,
  required List<ReducedLevel> levels,
  required Stream<T> Function(String path) read,
  bool Function(T value)? nothingSaved,
}) => _chain(
  [collection, for (final level in levels) level.pathOf(collection)],
  read,
  (primary, fallback) => watchWithPermissionFallback(
    primary: primary,
    fallback: fallback,
    nothingSaved: nothingSaved,
  ),
);

/// Reads once what [watchFullOrReduced] listens to.
Future<T> fetchFullOrReduced<T>({
  required String collection,
  required List<ReducedLevel> levels,
  required Future<T> Function(String path) read,
}) => _chain(
  [collection, for (final level in levels) level.pathOf(collection)],
  read,
  (primary, fallback) =>
      fetchWithPermissionFallback(primary: primary, fallback: fallback),
);

R _chain<R>(
  List<String> paths,
  R Function(String path) read,
  R Function(R Function() primary, R Function() fallback) either,
) => paths.length == 1
    ? read(paths.single)
    : either(
        () => read(paths.first),
        () => _chain(paths.sublist(1), read, either),
      );

/// Pages of the full records of [collection] or, for a reader the rules
/// refuse them, of the first of [levels] they allow.
LivePager<T> pageFullOrReduced<T>({
  required String collection,
  required List<ReducedLevel> levels,
  required LivePager<T> Function(String path) read,
}) => levels.isEmpty
    ? read(collection)
    : _FullOrReducedPager(collection, levels, read);

class _FullOrReducedPager<T> implements LivePager<T> {
  _FullOrReducedPager(this._collection, this._levels, this._read);

  final String _collection;
  final List<ReducedLevel> _levels;
  final LivePager<T> Function(String path) _read;

  /// The pager opened last: the one whose rows are shown.
  LivePager<T>? _active;

  @override
  late final Stream<LivePages<T>> pages = watchFullOrReduced(
    collection: _collection,
    levels: _levels,
    read: (path) => (_active = _read(path)).pages,
    nothingSaved: (pages) => pages.nothingSaved,
  );

  @override
  void loadMore() => _active?.loadMore();
}

/// Whether an offline device answered with nothing because it saved nothing.
extension NothingSavedQuery<T> on QuerySnapshot<T> {
  bool get nothingSaved => docs.isEmpty && metadata.isFromCache;
}

/// Whether an offline device answered with nothing because it saved nothing.
extension NothingSavedDocument<T> on DocumentSnapshot<T> {
  bool get nothingSaved => !exists && metadata.isFromCache;
}
