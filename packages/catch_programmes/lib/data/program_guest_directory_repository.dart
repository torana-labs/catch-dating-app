import 'dart:convert';

import 'package:catch_account/account.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/cursor_page.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/live_paged_query.dart';
import 'package:catch_platform/streams/combine_latest.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_guest_directory_repository.g.dart';

/// The program guest directory read from `programGuestDirectoryViews`
/// (#2306) instead of the `listProgramGuests` callable: one row per guest
/// (its fields and function rows), household and group, kept by triggers.
/// The trigger resolves names, phones and emails from the workspace field
/// assertions, so the phone never holds that evidence.
///
/// Rules admit the program owner and a guest relations duty from one
/// assignment covering the whole program. Offline the listener is gated on
/// the account's access view by the same instants
/// ([ProgramAccessView.holdsGuestDirectory]), so cached rows stop when the
/// duty does. Guest, household and RSVP writes stay callables fenced by the
/// revisions the rows carry; the list shows their result once the trigger
/// rewrites the row.
class ProgramGuestDirectoryRepository {
  const ProgramGuestDirectoryRepository(this._firestore, this._access);

  static const collection = 'programGuestDirectoryViews';

  /// Guests are read this many at a time, in name order (the callable's
  /// page size).
  static const pageSize = 200;

  /// Households and groups are read this many at a time.
  static const joinPageSize = 500;

  /// The most guests, or households, one program lists. Counts and reply
  /// totals come from these rows, so the list is read whole.
  static const maxRows = 5000;

  final FirebaseFirestore _firestore;
  final ProgramAccessRepository _access;

  static const _context = BackendErrorContext(
    service: BackendService.firestore,
    action: 'load program guests',
    resource: collection,
  );

  /// Every guest with the households, function rows and groups they name,
  /// live, while the account holds the guest directory.
  Stream<ProgramGuestListPage> watchGuests(String programId, String uid) =>
      _access.gated<ProgramGuestListPage>(
        programId,
        uid,
        needs: const {},
        allows: (state) => state.view!.holdsGuestDirectory(state.evaluatedAt),
        scopeOf: (state) => 'guestDirectory',
        data: (state) => _wholeList(programId),
      );

  Stream<ProgramGuestListPage> _wholeList(String programId) => combineLatest(
    _rows(_guests(programId), pageSize: pageSize),
    combineLatest(
      _rows(_kind(programId, 'household'), pageSize: joinPageSize),
      _rows(_kind(programId, 'group'), pageSize: joinPageSize),
      (households, groups) => (households: households, groups: groups),
    ),
    (guests, joins) => ProgramGuestListPage.fromDirectoryRows(
      programId: programId,
      guests: guests,
      households: joins.households,
      groups: joins.groups,
    ),
  );

  /// One page of guests in name order, read once, for the program inbox
  /// audience. [cursor] is the previous page's [CursorPage.nextCursor]: the
  /// last guest's name and id, so a page resumes even if that guest has since
  /// gone.
  Future<CursorPage<ProgramGuestRow, String>> guestPage(
    String programId, {
    int limit = pageSize,
    String? cursor,
  }) => withBackendErrorContext(() async {
    var query = _guests(programId);
    if (cursor != null) query = query.startAfter(_cursorValues(cursor));
    final snapshot = await query.limit(limit + 1).get();
    final visible = snapshot.docs.take(limit).toList(growable: false);
    final hasMore = snapshot.docs.length > limit && visible.isNotEmpty;
    return CursorPage(
      items: [
        for (final doc in visible) programGuestRowFromDirectory(doc.data()),
      ],
      hasMore: hasMore,
      nextCursor: hasMore ? _cursorOf(visible.last) : null,
    );
  }, context: _context);

  static String _cursorOf(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final guest = programGuestRowFromDirectory(doc.data());
    return jsonEncode([guest.displayName, guest.guestId]);
  }

  static List<Object?> _cursorValues(String cursor) {
    final values = jsonDecode(cursor);
    if (values is! List ||
        values.length != 2 ||
        values.any((value) => value is! String)) {
      throw const FormatException('Unknown guest page cursor.');
    }
    return values;
  }

  /// Guests in name order; equal names follow their guest id, which is
  /// unique within the kind, so a cursor never skips or repeats one.
  // firestore-index: programGuestDirectoryViews(programId:ASCENDING, kind:ASCENDING, guest.displayName:ASCENDING, sourceId:ASCENDING)
  Query<Map<String, dynamic>> _guests(String programId) => _firestore
      .collection(collection)
      .where('programId', isEqualTo: programId)
      .where('kind', isEqualTo: 'guest')
      .orderBy('guest.displayName')
      .orderBy('sourceId');

  /// Every household or group row of the program; equality filters and the
  /// document id only, so no composite index.
  Query<Map<String, dynamic>> _kind(String programId, String kind) => _firestore
      .collection(collection)
      .where('programId', isEqualTo: programId)
      .where('kind', isEqualTo: kind)
      .orderBy(FieldPath.documentId);

  /// Every row of [query], live.
  Stream<List<Map<String, dynamic>>> _rows(
    Query<Map<String, dynamic>> query, {
    required int pageSize,
  }) => watchWholeList(
    LivePagedQuery(
      query: query,
      pageSize: pageSize,
      maxRows: maxRows,
      convert: (doc) => doc.data(),
      errorContext: _context,
    ),
  );
}

// keepalive: account-free: a stateless repository over account-free SDK
// singletons.
@Riverpod(keepAlive: true)
ProgramGuestDirectoryRepository programGuestDirectoryRepository(Ref ref) =>
    ProgramGuestDirectoryRepository(
      ref.watch(firebaseFirestoreProvider),
      ref.watch(programAccessRepositoryProvider),
    );

/// The program's guests with their households, function rows and groups,
/// live. `programGuestListProvider` reads it for the guest list, the
/// guest desk and the planner.
@riverpod
Stream<ProgramGuestListPage> programGuestDirectoryStream(
  Ref ref,
  String programId,
) => ref.watchSignedIn(
  'view program guests',
  (uid) => ref
      .watch(programGuestDirectoryRepositoryProvider)
      .watchGuests(programId, uid),
);
