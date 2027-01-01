import 'package:catch_account/account.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/data/program_assistant_views_repository.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_planner_repository.g.dart';

/// The planner's program-wide reads and commands that are not setup:
/// planned messages (program moments) and how guest pages look. The
/// planned messages are a listener (#1339) on `organizerMomentViews`, gated
/// on the communications duty (the owner holds it) so cached rows stop when
/// it ends; the WhatsApp sender new messages send through comes from the
/// display-safe `programSenderViews` (#2306).
class ProgramPlannerRepository {
  const ProgramPlannerRepository(
    this._functions,
    this._firestore,
    this._access,
  );

  /// A program's planned messages; the callable read every one.
  static const maxMessages = 200;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _firestore;
  final ProgramAccessRepository _access;

  static const _viewsContext = BackendErrorContext(
    service: BackendService.firestore,
    action: 'load the planned messages',
    resource: 'organizerMomentViews',
  );

  static Map<String, Object?> _scope(String programId) => {
    'kind': 'program',
    'programId': programId,
  };

  /// The program's planned messages with what each has sent and when it
  /// runs next, live.
  Stream<ProgramPlannedMessages> watchMessages(String programId, String uid) =>
      _access.gated<ProgramPlannedMessages>(
        programId,
        uid,
        needs: const {},
        allows: (state) => state.view!.holdsDuty(
          ProgramStaffDuty.communications,
          state.evaluatedAt,
        ),
        scopeOf: (state) => 'messages',
        data: (state) => withBackendErrorStream(
          () => _firestore
              .collection('organizerMomentViews')
              .where('scopeKind', isEqualTo: 'program')
              .where('programId', isEqualTo: programId)
              .limit(maxMessages)
              .snapshots()
              .map(
                (snapshot) => ProgramPlannedMessages.fromViews([
                  for (final doc in snapshot.docs) doc.data(),
                ]),
              ),
          context: _viewsContext,
        ),
      );

  /// The id to save one new message under. Every try to save it uses the same
  /// one, so a try that half worked is finished, not repeated.
  String newMessageId() => _firestore.collection('organizerMoments').doc().id;

  /// Saves [draft] as the draft moment [momentId], new or revised, and
  /// returns that id. With [approve], it is armed under the caller's
  /// approval, so it is scheduled.
  Future<String> saveMessage({
    required String programId,
    required String senderConnectionId,
    required ProgramMessageDraft draft,
    required String momentId,
    bool approve = false,
  }) => _saveMoment(
    UpsertOrganizerMomentCallableRequest(
      scope: _scope(programId),
      momentId: momentId,
      name: draft.name,
      initiation: draft.initiationJson(),
      sense: 'audience',
      audience: draft.audienceJson(),
      action: {
        'kind': 'sendTemplate',
        'connectionId': senderConnectionId,
        'templateId': draft.template.key,
        'variables': <String, String>{},
      },
      anchor: draft.anchorJson(),
    ),
    approve: approve,
  );

  /// Saves [alert] as the moment [momentId], turned on or off. A revised
  /// moment goes back to a draft, so saving without [turnOn] turns it off.
  Future<String> saveAlert({
    required String programId,
    required String momentId,
    required String name,
    required ProgramStaffAlert alert,
    required bool turnOn,
  }) => _saveMoment(
    UpsertOrganizerMomentCallableRequest(
      scope: _scope(programId),
      momentId: momentId,
      name: name,
      initiation: alert.initiation,
      sense: 'audience',
      audience: alert.audience,
      action: alert.actionJson(),
    ),
    approve: turnOn,
  );

  Future<String> _saveMoment(
    UpsertOrganizerMomentCallableRequest request, {
    required bool approve,
  }) async {
    final saved = await _call(
      name: 'upsertOrganizerMoment',
      payload: request.toJson(),
      action: 'save the planned message',
      parse: _momentId,
    );
    if (!approve) return saved;
    return _call(
      name: 'armOrganizerMoment',
      payload: OrganizerMomentActionCallableRequest(
        scope: request.scope,
        momentId: saved,
      ).toJson(),
      action: 'schedule the planned message',
      parse: _momentId,
    );
  }

  /// Records that a host says this program's guests agreed to hear from them
  /// on WhatsApp. [termsVersion] names the words the host saw; the server
  /// keeps the first answer.
  Future<void> confirmWhatsapp({
    required String programId,
    required String termsVersion,
  }) => _call(
    name: 'confirmProgramWhatsapp',
    payload: {'programId': programId, 'termsVersion': termsVersion},
    action: 'save your answer',
    parse: (_) {},
  );

  /// Saves how the guest pages look, fenced by the program revision.
  Future<int> saveBranding({
    required String programId,
    required int expectedRevision,
    required ProgramBranding branding,
  }) => _call(
    name: 'updateOrganizerProgram',
    payload: UpdateOrganizerProgramCallableRequest(
      programId: programId,
      expectedRevision: expectedRevision,
      branding: branding.toJson(),
    ).toJson(),
    action: 'save how guest pages look',
    parse: (data) => ProgramMutationResult.fromCallableData(data).revision,
  );

  /// Mints a driver (`driverTrip`, subject = trip id), vendor
  /// (`vendorRunSheet`, subject = vendor id), hotel front desk
  /// (`hotelHandover`, subject = hotel id) or hotel porter (`hamperPorter`,
  /// subject = hotel id) web link token. The website pages that open it
  /// are P4.10.
  Future<({String token, DateTime expiresAt})> issueWebLink({
    required String programId,
    required ProgramWebLinkKind kind,
    required String subjectId,
  }) => _call(
    name: 'issueProgramWebLink',
    payload: IssueProgramWebLinkCallableRequest(
      programId: programId,
      kind: kind.name,
      subjectId: subjectId,
    ).toJson(),
    action: 'share the link',
    parse: (data) {
      final map = requiredMap(data, 'web link');
      return (
        token: requiredString(map, 'token'),
        expiresAt: requiredDateTime(map, 'expiresAtMillis'),
      );
    },
  );

  static String _momentId(Object? data) {
    if (data is Map<Object?, Object?> &&
        data['moment'] is Map<Object?, Object?>) {
      final id = (data['moment']! as Map<Object?, Object?>)['momentId'];
      if (id is String && id.isNotEmpty) return id;
    }
    throw const FormatException('Invalid planned message payload.');
  }

  Future<T> _call<T>({
    required String name,
    required Map<String, Object?> payload,
    required String action,
    required T Function(Object?) parse,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return parse(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: name,
    ),
  );
}

/// Who a program web link is for.
enum ProgramWebLinkKind {
  driverTrip,
  vendorRunSheet,
  hotelHandover,
  hamperPorter,

  /// The family's counts-only page; its subject is the program itself.
  family,
}

// keepalive: account-free: one stateless facade over account-free SDK
// singletons shared by the planner screens.
@Riverpod(keepAlive: true)
ProgramPlannerRepository programPlannerRepository(Ref ref) =>
    ProgramPlannerRepository(
      ref.watch(firebaseFunctionsProvider),
      ref.watch(firebaseFirestoreProvider),
      ref.watch(programAccessRepositoryProvider),
    );

/// The program's planned messages, live.
@riverpod
Stream<ProgramPlannedMessages> programPlannedMessages(
  Ref ref,
  String programId,
) => ref.watchSignedIn(
  'view the planned messages',
  (uid) =>
      ref.watch(programPlannerRepositoryProvider).watchMessages(programId, uid),
);

/// The WhatsApp sender new planned messages send through, or null: the
/// organiser's first active sender, as `listOrganizerMoments` offered it.
@riverpod
Future<String?> programMessageSender(Ref ref, String programId) async =>
    programMessageSenderFromView(
      await ref.watch(programSenderViewStreamProvider(programId).future),
    );
