import 'dart:async';

import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_fixtures.dart';

final _marigoldDetail = OrganizerProgramDetail(
  program: OrganizerProgramSettings(
    programId: plannerProgram.programId,
    organizerId: plannerProgram.organizerId,
    kind: plannerProgram.kind,
    title: plannerProgram.title,
    timezone: plannerProgram.timezone,
    status: plannerProgram.status,
    startsAt: plannerProgram.startsAt,
    endsAt: plannerProgram.endsAt,
    capabilities: plannerProgram.capabilities,
    revision: plannerProgram.revision,
    branding: const ProgramBranding(
      color: ProgramBrandColor.marigold,
      coverImagePath: null,
      creditLine: null,
    ),
  ),
  functions: const [],
  pickupPoints: const [],
  hotels: const [],
  counts: const {},
);

ProviderContainer _container(Future<OrganizerProgramDetail> Function() read) {
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      organizerProgramDetailProvider(
        plannerProgramId,
      ).overrideWith((ref) => read()),
    ],
  );
  addTearDown(container.dispose);
  container.listen(hostProgramFormatProvider(plannerProgramId), (_, _) {});
  return container;
}

void main() {
  test('a page takes the default color, then the program’s own', () async {
    final read = Completer<OrganizerProgramDetail>();
    final container = _container(() => read.future);
    final format = hostProgramFormatProvider(plannerProgramId);
    expect(container.read(format), CatchFormat.nightsOut);

    read.complete(_marigoldDetail);
    await container.read(
      organizerProgramDetailProvider(plannerProgramId).future,
    );
    await container.pump();
    expect(container.read(format), CatchFormat.dinner);
  });

  test('a program that cannot be read leaves the default color', () async {
    final container = _container(() async => throw StateError('offline'));
    await expectLater(
      container.read(organizerProgramDetailProvider(plannerProgramId).future),
      throwsStateError,
    );
    await container.pump();
    expect(
      container.read(hostProgramFormatProvider(plannerProgramId)),
      CatchFormat.nightsOut,
    );
  });
}
