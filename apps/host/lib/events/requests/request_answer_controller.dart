import 'package:catch_events/events.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/events/requests/request_sort_controller.dart';
import 'package:catch_host_app/forms/sort/answer_lots.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'request_answer_controller.g.dart';

/// Answers one event's requests to join by pile. It keeps itself alive until
/// everyone has a result, whichever page the host is on.
@riverpod
class HostEventRequestAnswerController
    extends _$HostEventRequestAnswerController {
  @override
  HostApplicationAnswerState build(String eventId) =>
      const HostApplicationAnswerState();

  Future<void> send(Map<String, HostAnswerPerson> people) async {
    if (state.sending || people.isEmpty) return;
    final open = ref.keepAlive();
    final repository = ref.read(eventRepositoryProvider);
    await sendHostAnswers(
      people,
      limit: EventRepositoryActions.answerLimit,
      send: (lot) async {
        final outcomes = await repository.answerRequests(
          eventId: eventId,
          piles: {
            for (final MapEntry(:key, :value) in lot.entries)
              key: eventRequestPile(value),
          },
        );
        return {
          for (final MapEntry(:key, :value) in outcomes.entries)
            key: switch (value) {
              EventRequestAnswerOutcome.sent =>
                HostApplicationAnswerOutcome.sent,
              EventRequestAnswerOutcome.answered =>
                HostApplicationAnswerOutcome.answered,
              EventRequestAnswerOutcome.moved =>
                HostApplicationAnswerOutcome.moved,
              EventRequestAnswerOutcome.unavailable =>
                HostApplicationAnswerOutcome.unavailable,
              EventRequestAnswerOutcome.full =>
                HostApplicationAnswerOutcome.full,
              EventRequestAnswerOutcome.notAllowed =>
                HostApplicationAnswerOutcome.notAllowed,
              EventRequestAnswerOutcome.failed =>
                HostApplicationAnswerOutcome.failed,
            },
        };
      },
      show: (answer) => state = answer,
    );
    open.close();
  }

  /// Puts the result away.
  void clear() {
    if (!state.sending) state = const HostApplicationAnswerState();
  }
}
