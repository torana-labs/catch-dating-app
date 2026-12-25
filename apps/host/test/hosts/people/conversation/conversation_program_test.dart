import 'package:catch_host_app/people/conversation/conversation_program_controller.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ProviderContainer _container({required String organizerId}) =>
    ProviderContainer.test(
      overrides: [
        organizerProgramViewStreamProvider('older-program').overrideWith(
          (ref) => Stream.value({
            'programId': 'older-program',
            'organizerId': organizerId,
            'kind': 'wedding',
            'title': 'Older program',
            'status': 'active',
            'revision': 1,
            'functions': const <Object?>[],
          }),
        ),
      ],
    );

void main() {
  final provider = hostInboxProgramProvider('org', 'older-program');

  test('a program missing from the menu opens from its own view', () async {
    final container = _container(organizerId: 'org');
    container.listen(provider, (_, _) {});
    expect((await container.read(provider.future)).title, 'Older program');
  });

  test("another organizer's program is refused", () async {
    final container = _container(organizerId: 'foreign');
    container.listen(provider, (_, _) {});
    await expectLater(container.read(provider.future), throwsStateError);
  });
}
