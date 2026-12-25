import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/domain/organizer_program_views.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'conversation_program_controller.g.dart';

/// The program an Inbox scope names, once its own view says it belongs to
/// this organizer.
///
/// The latest-50 program menu is a navigation convenience, not authority.
/// This reads the exact program's view, which rules admit only its setup
/// readers to. Only its identity and title are watched, so a setup-list
/// change does not run it again.
@riverpod
Future<OrganizerProgramSummary> hostInboxProgram(
  Ref ref,
  String organizerId,
  String programId,
) async {
  final identity = await ref.watch(
    organizerProgramViewStreamProvider(programId).selectAsync(
      (view) => (
        programId: view['programId'],
        organizerId: view['organizerId'],
        title: view['title'],
        kind: view['kind'],
        status: view['status'],
        revision: view['revision'],
      ),
    ),
  );
  if (identity.programId != programId || identity.organizerId != organizerId) {
    throw StateError('Program is unavailable for this organizer.');
  }
  return organizerProgramSummaryFromView({
    'programId': identity.programId,
    'title': identity.title,
    'kind': identity.kind,
    'status': identity.status,
    'revision': identity.revision,
  });
}
