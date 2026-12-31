import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_host_app/forms/sort/application_answer_controller.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/application_sort_fakes.dart';

final _provider = hostApplicationAnswerControllerProvider(
  organizerId: 'org-1',
  formId: 'form-1',
);

void main() {
  late SortApplicationsFake applications;
  late ProviderContainer container;

  setUp(() {
    applications = SortApplicationsFake();
    container = ProviderContainer(
      overrides: [
        hostApplicationRepositoryProvider.overrideWithValue(applications),
      ],
    );
    addTearDown(container.dispose);
  });

  test('lets people in first, a lot at a time, with nobody watching', () async {
    final people = <String, HostAnswerPerson>{
      for (var index = 0; index < 20; index++)
        'no-$index': (name: 'No $index', pile: HostApplicationPile.notNow),
      for (var index = 0; index < 20; index++)
        'in-$index': (name: 'In $index', pile: HostApplicationPile.letIn),
    };
    await container.read(_provider.notifier).send(people);
    expect(applications.answered.map((lot) => lot.length), [25, 15]);
    expect(applications.answered.expand((lot) => lot.values).take(20).toSet(), {
      HostApplicationPile.letIn,
    });
    // The page closed meanwhile; the next one starts afresh.
    await flushTestEventQueue();
    expect(container.read(_provider).started, isFalse);
  });

  test('a lot that fails stops the rest, and each can go again', () async {
    final watching = container.listen(_provider, (_, _) {});
    applications.answerOutcomes = null;
    await container.read(_provider.notifier).send({
      for (var index = 0; index < 30; index++)
        'in-$index': (name: 'In $index', pile: HostApplicationPile.letIn),
    });
    final state = watching.read();
    expect(applications.answered, hasLength(1));
    expect(state.sending, isFalse);
    expect(state.failed, hasLength(30));
  });
}
