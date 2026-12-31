import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_pile_keeper.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_route_state.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_submission_controller.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_programmes/data/phone_contact_picker.dart';
import 'package:catch_programmes/data/phone_import_adapter.dart';
import 'package:catch_programmes/data/phone_import_pile_store.dart';
import 'package:catch_programmes/data/phone_import_retry_store.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/phone_contact_reference.dart';
import 'package:catch_programmes/domain/phone_import_access.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_number.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'phone_import_route_controller.g.dart';

/// Canonical entry composition and fresh access checks. Route widgets own
/// subscriptions, navigation and Flutter lifetime mechanics, not repositories.
@riverpod
class PhoneImportRouteController extends _$PhoneImportRouteController {
  PhoneImportPileKeeper? _keeper;

  @override
  void build() {}

  String? readAccountId() =>
      ref.mounted ? ref.read(authRepositoryProvider).currentUser?.uid : null;

  void _assertCurrent(String account, bool Function() isCurrent) {
    if (!ref.mounted || !isCurrent() || readAccountId() != account) {
      throw const PermissionException(
        'The wedding or signed-in account changed.',
      );
    }
  }

  Future<ProgramWorkAccess> refreshAccess({
    required String programId,
    required String? accountId,
    String? organizerId,
    required bool Function() isCurrent,
  }) async {
    if (accountId == null) {
      throw const SignInRequiredException('import wedding guests');
    }
    _assertCurrent(accountId, isCurrent);
    final ProgramWorkAccess access;
    try {
      access = await ref
          .read(programWorkRepositoryProvider)
          .getWorkAccess(programId, snapshotAccountId: accountId);
    } on AppException catch (error) {
      if (error is PermissionException || error is DocumentNotFoundException) {
        await _dropPile(accountId, programId);
      }
      rethrow;
    }
    _assertCurrent(accountId, isCurrent);
    final allowed = canImportWeddingPhoneContacts(access, DateTime.now());
    if (!allowed && access.programId == programId) {
      await _dropPile(accountId, programId);
    }
    if (access.programId != programId ||
        (organizerId != null && organizerId != access.organizerId) ||
        !allowed) {
      throw const PermissionException(
        'Current wedding-wide guest access is required.',
      );
    }
    return access;
  }

  /// This account may not see the wedding's guests any more, so what it
  /// picked for them goes from this phone.
  Future<void> _dropPile(String accountId, String programId) async {
    if (!ref.mounted) return;
    try {
      final keeper = _keeper;
      if (keeper != null && keeper.programId == programId) {
        await keeper.drop();
      } else {
        await ref
            .read(phoneImportPileStoreProvider)
            .remove(accountId, programId);
      }
    } on AppException {
      // The refusal is what the page shows; the next open drops it again.
    }
  }

  Future<PhoneImportRouteSession> open({
    required String programId,
    required bool Function() isCurrent,
  }) async {
    final account = readAccountId();
    if (account == null) {
      throw const SignInRequiredException('import wedding guests');
    }
    final access = await refreshAccess(
      programId: programId,
      accountId: account,
      isCurrent: isCurrent,
    );
    final review = PhoneImportController(
      picker: const NativePhoneContactPicker(),
      homeDialCode: access.timezone == 'Asia/Kolkata' ? indiaDialCode : null,
      contactReferenceId: (localId) => phoneContactReferenceId(
        accountId: account,
        programId: programId,
        localContactId: localId,
      ),
    );
    final keeper = PhoneImportPileKeeper(
      review: review,
      store: ref.read(phoneImportPileStoreProvider),
      accountId: account,
      programId: programId,
      organizerId: access.organizerId,
      weddingName: access.title,
    );
    final submission = PhoneImportSubmissionController(
      review: review,
      adapter: PhoneImportAdapter(
        workRepository: ref.read(programWorkRepositoryProvider),
        setupRepository: ref.read(programSetupRepositoryProvider),
        currentAccountId: readAccountId,
        currentProgramId: () => ref.mounted && isCurrent() ? programId : null,
      ),
      retryStore: PhoneImportRetryStore(
        storage: ref.read(commandJournalStorageProvider),
        currentAccountId: readAccountId,
      ),
      accountId: account,
      programId: programId,
      organizerId: access.organizerId,
      familySideLabels: const {
        PhoneImportFamilySide.partnerOne: 'Partner one family',
        PhoneImportFamilySide.partnerTwo: 'Partner two family',
        PhoneImportFamilySide.both: 'Both families',
      },
      savePile: keeper.flush,
    );
    _keeper = keeper;
    try {
      await keeper.open();
      await submission.initialize();
      final currentAccess = await refreshAccess(
        programId: programId,
        accountId: account,
        organizerId: access.organizerId,
        isCurrent: isCurrent,
      );
      if (currentAccess.isManager != access.isManager) {
        throw const PermissionException(
          'Current wedding-wide guest access must be reviewed again.',
        );
      }
      return PhoneImportRouteSession(
        accountId: account,
        access: currentAccess,
        review: review,
        submission: submission,
        keeper: keeper,
      );
    } catch (_) {
      keeper.close();
      submission.dispose();
      review.dispose();
      rethrow;
    }
  }
}
