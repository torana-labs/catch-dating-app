import 'package:catch_host_app/programs/planner/program_import_detach_controller.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_import_differences_controller.g.dart';

/// The guests waiting for an answer about their details, for someone who may
/// give one: settling takes the same duty as detaching a journey. Nothing
/// while they load, or when they cannot be read; adding a list goes on.
@riverpod
ProgramGuestDifferences? hostProgramImportDifferences(
  Ref ref,
  String programId,
) => ref.watch(hostProgramImportCanDetachProvider(programId))
    ? catchAsyncStateFromAsyncValue(
        ref.watch(programGuestDifferencesProvider(programId)),
      ).value
    : null;

/// Settles which of a guest's differing details are right, then reads who is
/// left. The guest list's own listener shows the change.
@riverpod
class HostProgramImportDifferenceCommands
    extends _$HostProgramImportDifferenceCommands {
  static final settleMutation = Mutation<void>();

  @override
  void build() {}

  Future<void> settle({
    required String programId,
    required ProgramGuestDifference guest,
    required Map<ProgramGuestField, ProgramGuestFieldOption> choices,
  }) async {
    await ref
        .read(programSetupRepositoryProvider)
        .settleGuestDifference(
          programId: programId,
          guest: guest,
          choices: choices,
        );
    recheck(programId);
  }

  /// Reads again who is waiting: a list was added, or a guest was settled.
  void recheck(String programId) => ref.read(cacheTagsProvider).invalidate({
    ProgramGuestDifferencesTag(programId),
  });
}
