import 'dart:convert';

import 'package:catch_live/domain/event_assistance_parsing.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_assistance_runtime_result.dart';
import 'package:catch_live/domain/event_assistance_runtime_scope.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_test_support/repo_file.dart';

Map<Object?, Object?> fixture() => assistanceObject(
  jsonDecode(
    repoFile(
      'packages/catch_test_support/lib/event_success/fixtures/runtime_senders.json',
    ).readAsStringSync(),
  ),
);
EventAssistanceRuntimeScope fixtureScope(Map<Object?, Object?> f) {
  final view = assistanceObject(assistanceObject(f['initial'])['view']);
  final context = assistanceObject(view['context']);
  return EventAssistanceRuntimeScope(
    organizerId: context['organizerId']! as String,
    eventId: context['eventId']! as String,
  );
}

AssistanceRuntimeView readFixture(Map<Object?, Object?> f) =>
    AssistanceRuntimeResult.fromCallableData(
      f['initial'],
      expectedScope: fixtureScope(f),
    ).view;

/// What the manager asked for, as the server saved it with its own senders.
AssistanceRuntimeConfiguration fixtureConfiguration(Map<Object?, Object?> f) {
  final view = assistanceObject(assistanceObject(f['applied'])['view']);
  return AssistanceRuntimeConfiguration.fromJson(
    assistanceObject(view['runtime'])['configuration'],
  );
}
