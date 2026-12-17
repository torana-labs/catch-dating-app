import 'dart:convert';

import 'package:catch_dating_app/contexts/live/domain/event_assistance_parsing.dart';
import 'package:catch_dating_app/contexts/live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_dating_app/contexts/live/domain/event_assistance_runtime_result.dart';
import 'package:catch_dating_app/contexts/live/domain/event_assistance_runtime_scope.dart';
import 'package:catch_dating_app/contexts/live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_test_support/repo_file.dart';

Map<Object?, Object?> fixture() => assistanceObject(
  jsonDecode(
    repoFile(
      'test/event_success/fixtures/runtime_senders.json',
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
AssistanceRuntimeConfiguration fixtureConfiguration(Map<Object?, Object?> f) =>
    AssistanceRuntimeConfiguration.fromJson(
      assistanceObject(
        assistanceObject(f['input'])['command'],
      )['configuration'],
    );
