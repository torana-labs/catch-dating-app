import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_host_app/forms/sort/answer_lots.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'application_answer_controller.g.dart';

/// Sends one form's piles: the people who are in first, then the ones who
/// are not, a lot at a time. It keeps itself alive until everyone has a
/// result, whichever page the host is on.
@riverpod
class HostApplicationAnswerController
    extends _$HostApplicationAnswerController {
  @override
  HostApplicationAnswerState build({
    required String organizerId,
    required String formId,
  }) => const HostApplicationAnswerState();

  Future<void> send(Map<String, HostAnswerPerson> people) async {
    if (state.sending || people.isEmpty) return;
    final open = ref.keepAlive();
    final repository = ref.read(hostApplicationRepositoryProvider);
    await sendHostAnswers(
      people,
      limit: HostApplicationRepository.answerLimit,
      send: (lot) =>
          repository.answerApplications(organizerId: organizerId, piles: lot),
      show: (answer) => state = answer,
    );
    open.close();
  }

  /// Puts the result away.
  void clear() {
    if (!state.sending) state = const HostApplicationAnswerState();
  }
}
