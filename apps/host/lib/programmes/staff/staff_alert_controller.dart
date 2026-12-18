import 'package:catch_dating_app/contexts/programmes/data/program_work_repository.dart';
import 'package:catch_dating_app/contexts/programmes/domain/program_live_models.dart';
import 'package:catch_host_app/programmes/staff/staff_alert_actions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'staff_alert_controller.g.dart';

/// The command that resolves live alerts.
@riverpod
HostStaffAlertActions hostStaffAlertActions(Ref ref) =>
    HostStaffAlertActions(ref);

/// Resolves live alerts for the staff and planner boards.
class HostStaffAlertActions {
  HostStaffAlertActions(this._ref);

  final Ref _ref;

  /// Runs [action] on [alert] through `resolveProgramAlert`; the live board
  /// listener delivers the result when the alert's view follows. Returns
  /// false when the server refused it (for example, someone else changed the
  /// alert first).
  Future<bool> resolve(
    String programId,
    ProgramLiveAlert alert,
    ProgramAlertAction action,
  ) async {
    final repository = _ref.read(programWorkRepositoryProvider);
    try {
      await repository.resolveAlert(
        programId: programId,
        alert: alert,
        action: action,
        requestId: staffAlertRequestId(),
      );
      return true;
    } on Object {
      return false;
    }
  }
}
