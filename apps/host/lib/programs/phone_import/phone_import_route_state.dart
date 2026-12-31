import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_pile_keeper.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_submission_controller.dart';
import 'package:catch_programmes/domain/program_models.dart';

/// One visit to a wedding's pile. The pile outlives it on this phone, and a
/// lot without an answer has its own place in the command database.
class PhoneImportRouteSession {
  const PhoneImportRouteSession({
    required this.accountId,
    required this.access,
    required this.review,
    required this.submission,
    this.keeper,
  });
  final String accountId;
  final ProgramWorkAccess access;
  final PhoneImportController review;
  final PhoneImportSubmissionController submission;
  final PhoneImportPileKeeper? keeper;

  void dispose() {
    keeper?.close();
    submission.dispose();
    review.dispose();
  }
}
