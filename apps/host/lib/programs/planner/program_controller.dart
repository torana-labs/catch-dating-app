import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_controller.g.dart';

/// The program the planner screens read: `getOrganizerProgram` for the
/// settings, schedule, pickup points and hotels, and `listProgramGuests`
/// for the guests, households, groups and answers. Both are callables; the
/// schedule shows while the guest list is still loading.
@riverpod
HostProgramState hostProgramController(Ref ref, String programId) {
  final detail = catchAsyncStateFromAsyncValue(
    ref.watch(organizerProgramDetailProvider(programId)),
  );
  final guests = catchAsyncStateFromAsyncValue(
    ref.watch(programGuestListProvider(programId)),
  );
  final value = detail.value;
  if (value == null) {
    if (detail.error case final error?) {
      return HostProgramState(status: HostProgramStatus.error, error: error);
    }
    return const HostProgramState.loading();
  }
  return HostProgramState(
    status: HostProgramStatus.ready,
    detail: value,
    guests: guests.value,
    error: guests.error,
  );
}

/// The reads a program refresh invalidates: the program and its guest
/// list. Both refresh helpers below go through this one list.
List<ProviderOrFamily> hostProgramReads(String programId) => [
  organizerProgramDetailProvider(programId),
  programGuestListProvider(programId),
];

/// The command that reads program views again.
@riverpod
HostProgramReadActions hostProgramReadActions(Ref ref) =>
    HostProgramReadActions(ref);

/// Reads program views again, after a failed load or a pull to refresh.
class HostProgramReadActions {
  HostProgramReadActions(this._ref);

  final Ref _ref;

  /// Reads [reads] again: [hostProgramReads] or one of the planner
  /// screens' read lists.
  void refresh(Iterable<ProviderOrFamily> reads) =>
      reads.forEach(_ref.invalidate);
}

/// [hostProgramReads] read again through a [ProviderContainer] captured before an
/// `await`, so a write that finishes after its screen is gone still
/// refreshes the program. The full lists of groups and households are read
/// again too, so a new empty group or a moved guest shows at once.
void refreshHostProgramIn(ProviderContainer container, String programId) => [
  ...hostProgramReads(programId),
  programGuestGroupListProvider(programId),
  programHouseholdListProvider(programId),
].forEach(container.invalidate);
