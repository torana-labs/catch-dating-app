import 'package:catch_account/account.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/streams/clocked_listener.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_staff_invites_repository.g.dart';

/// Pending staff invites, read through a listener from `programStaffInvites`.
///
/// Two people see one: the person it is for, matched on the number they
/// signed in with, and the program's administrators. An invite leaves both
/// lists the moment it is used, canceled or runs out.
class ProgramStaffInvitesRepository {
  const ProgramStaffInvitesRepository(
    this._firestore,
    this._access,
    this._clock,
  );

  static const maxRows = 100;

  final FirebaseFirestore _firestore;
  final ProgramAccessRepository _access;
  final AppClock _clock;

  static const _context = BackendErrorContext(
    service: BackendService.firestore,
    action: 'load staff invites',
    resource: 'programStaffInvites',
  );

  /// The invites waiting for the account signed in with [phone].
  Stream<List<ProgramStaffInvite>> watchForPhone(String phone) =>
      _live(_pending('phoneE164', phone));

  /// Everyone invited to the program who hasn't joined yet.
  Stream<List<ProgramStaffInvite>> watchForProgram(
    String programId,
    String uid,
  ) => _live(
    _access.gated<List<ProgramStaffInvite>>(
      programId,
      uid,
      needs: const {},
      allows: (state) => state.view!.holdsDuty(
        ProgramStaffDuty.programAdmin,
        state.evaluatedAt,
      ),
      scopeOf: (state) => 'invites',
      data: (state) => _pending('programId', programId),
    ),
  );

  Stream<List<ProgramStaffInvite>> _pending(String field, String value) =>
      withBackendErrorStream(
        () => _firestore
            .collection('programStaffInvites')
            .where(field, isEqualTo: value)
            .where('status', isEqualTo: 'pending')
            .limit(maxRows)
            .snapshots()
            .map(
              (snapshot) => [
                for (final doc in snapshot.docs)
                  ProgramStaffInvite.fromMap(
                    doc.id,
                    doc.data(),
                    expiresAt: (doc.data()['expiresAt'] as Timestamp).toDate(),
                  ),
              ],
            ),
        context: _context,
      );

  Stream<List<ProgramStaffInvite>> _live(
    Stream<List<ProgramStaffInvite>> source,
  ) => clockedListener<List<ProgramStaffInvite>, List<ProgramStaffInvite>>(
    source,
    clock: _clock,
    build: liveProgramStaffInvites,
    nextRebuildAt: (invites) => invites.firstOrNull?.expiresAt,
  );
}

// keepalive: account-free: a stateless repository over account-free SDK
// singletons.
@Riverpod(keepAlive: true)
ProgramStaffInvitesRepository programStaffInvitesRepository(Ref ref) =>
    ProgramStaffInvitesRepository(
      ref.watch(firebaseFirestoreProvider),
      ref.watch(programAccessRepositoryProvider),
      ref.watch(appClockProvider),
    );

/// The invites waiting for the signed-in account. An account without a phone
/// number can't be invited, so it has none.
@riverpod
Stream<List<ProgramStaffInvite>> myProgramStaffInvites(Ref ref) =>
    ref.watchSignedIn('load your invites', (uid) {
      final user = catchAsyncStateFromAsyncValue(
        ref.watch(authStateChangesProvider),
      );
      if (user.error case final error?) return Stream.error(error);
      // Until the account is known this stays loading, never "no invites".
      if (!user.hasData) return const Stream.empty();
      final phone = user.value?.phoneNumber?.trim();
      return phone == null || phone.isEmpty
          ? Stream.value(const [])
          : ref
                .watch(programStaffInvitesRepositoryProvider)
                .watchForPhone(phone);
    });

/// The program's pending invites, live, for its administrators.
@riverpod
Stream<List<ProgramStaffInvite>> programStaffInvites(
  Ref ref,
  String programId,
) => ref.watchSignedIn(
  'view the team',
  (uid) => ref
      .watch(programStaffInvitesRepositoryProvider)
      .watchForProgram(programId, uid),
);
