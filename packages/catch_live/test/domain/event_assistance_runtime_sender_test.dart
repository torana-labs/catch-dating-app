import 'package:catch_kernel/brand.dart';
import 'package:catch_live/data/event_assistance_runtime_repository.dart';
import 'package:catch_live/domain/event_assistance_parsing.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_assistance_runtime_result.dart';
import 'package:catch_live/domain/event_assistance_runtime_sender.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/event_success/event_assistance_runtime_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_runtime_sender_fixtures.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

void main() {
  test(
    'native sender review matches the real server command and confirmation',
    () {
      final f = fixture();
      final view = readFixture(f);
      expect(view.senderSetup!.choices.map((c) => c.displayName), [
        'Fixture organizer',
        '${Brand.name} event updates',
        Brand.name,
      ]);
      expect(view.senderSetup!.choices.every((c) => c.canSelect), isTrue);
      final change = view.prepareChange(
        requestId: 'reviewed-senders',
        command: AssistanceRuntimeConfigure(fixtureConfiguration(f)),
      );
      expect(change.toJson(), f['input']);
      final schema = JsonSchema.create(
        contractSchema('SetEventAssistanceRuntimeConfigCallablePayload'),
      );
      expect(schema.validate(change.toJson()).isValid, isTrue);
      final saved = AssistanceRuntimeResult.fromCallableData(
        f['applied'],
        expectedScope: view.scope,
        expectedChange: change,
      );
      saved.requireChange(change, actorUid: 'host-1');
      expect(saved.view.status, AssistanceRuntimeStatus.configured);
      expect(() => change.senders!.clear(), throwsUnsupportedError);
      expect(() => view.senderSetup!.choices.clear(), throwsUnsupportedError);
    },
  );

  test(
    'closed sender pages reject private fields, duplicates and bad cursors',
    () {
      for (final kind in [
        'private',
        'duplicate',
        'channel',
        'cursor',
        'null',
      ]) {
        final f = fixture();
        final initial = assistanceObject(f['initial']);
        final view = assistanceObject(initial['view']);
        final setup = assistanceObject(view['senderSetup']);
        final choices = List<Object?>.from(setup['choices']! as List);
        switch (kind) {
          case 'private':
            choices[0] = {
              ...assistanceObject(choices[0]),
              'credential': 'private',
            };
          case 'duplicate':
            choices.add(choices.first);
          case 'channel':
            choices[0] = {
              ...assistanceObject(choices[0]),
              'routeId': 'marketingSms',
            };
          case 'cursor':
            setup['nextCursors'] = {'catchEventRcs': 'invalid/path'};
          case 'null':
            view['senderSetup'] = null;
        }
        setup['choices'] = choices;
        if (kind != 'null') view['senderSetup'] = setup;
        initial['view'] = view;
        expect(
          () => AssistanceRuntimeResult.fromCallableData(
            initial,
            expectedScope: fixtureScope(f),
          ),
          throwsFormatException,
          reason: kind,
        );
      }
    },
  );

  test('the server may use other senders than those shown', () {
    final f = fixture();
    final view = readFixture(f);
    final change = view.prepareChange(
      requestId: 'reviewed-senders',
      command: AssistanceRuntimeConfigure(fixtureConfiguration(f)),
    );
    Map<String, Object?> applied(String field, Object? value) {
      final answer = assistanceObject(fixture()['applied']);
      final saved = assistanceObject(answer['view']);
      final runtime = assistanceObject(saved['runtime']);
      final configuration = assistanceObject(runtime['configuration']);
      final options = assistanceObject(configuration['options']);
      options[field] = value;
      return {
        ...answer.cast<String, Object?>(),
        'view': {
          ...saved,
          'runtime': {
            ...runtime,
            'configuration': {...configuration, 'options': options},
          },
        },
      };
    }

    AssistanceRuntimeResult read(Map<String, Object?> answer) =>
        AssistanceRuntimeResult.fromCallableData(
          answer,
          expectedScope: view.scope,
          expectedChange: change,
        );
    final other = {'routeId': 'catchEventSms', 'senderId': 'other-sender'};
    expect(
      read(
        applied('routes', [other]),
      ).view.runtime!.configuration!.routes.single.senderId,
      'other-sender',
    );
    // Everything else must be what the manager asked for.
    expect(
      () => read(applied('responseDeadline', view.serverTime + 1)),
      throwsFormatException,
    );
  });

  test('each channel keeps its saved sender while it works', () {
    final f = fixture();
    final view = readFixture(f);
    final raw =
        assistanceObject(
              assistanceObject(
                assistanceObject(f['initial'])['view'],
              )['senderSetup'],
            )['choices']!
            as List;
    AssistanceRuntimeSenderChoice choice(
      Object? value, {
      String? senderId,
      String availability = 'eligible',
    }) => AssistanceRuntimeSenderChoice.fromJson({
      ...assistanceObject(value),
      'senderId': ?senderId,
      'availability': availability,
    }, view.scope);
    final whatsapp = choice(raw[0]);
    final spare = choice(raw[0], senderId: 'spare');
    final sms = choice(raw[2]);
    final saved = [
      AssistanceRuntimeRoute(route: spare.route, senderId: 'spare'),
    ];
    expect(platformRuntimeSenders([sms, whatsapp, spare]), [whatsapp, sms]);
    expect(platformRuntimeSenders([whatsapp, spare, sms], saved: saved), [
      spare,
      sms,
    ]);
    expect(
      platformRuntimeSenders([
        whatsapp,
        choice(raw[0], senderId: 'spare', availability: 'approvalExpired'),
      ], saved: saved),
      [whatsapp],
    );
    expect(
      platformRuntimeSenders([choice(raw[2], availability: 'setupRequired')]),
      isEmpty,
    );
  });

  test('unavailable or foreign sender cannot become an enabling command', () {
    for (final availability in AssistanceRuntimeSenderAvailability.values) {
      if (availability == AssistanceRuntimeSenderAvailability.eligible) {
        continue;
      }
      final f = fixture();
      final view = readFixture(f);
      final raw = assistanceObject(
        assistanceObject(assistanceObject(f['initial'])['view'])['senderSetup'],
      );
      final choices = (raw['choices']! as List)
          .map(
            (choice) => AssistanceRuntimeSenderChoice.fromJson({
              ...assistanceObject(choice),
              'availability': availability.name,
            }, view.scope),
          )
          .toList();
      expect(
        () => view.prepareChange(
          requestId: 'disabled',
          command: AssistanceRuntimeConfigure(fixtureConfiguration(f)),
          reviewedSenders: choices,
        ),
        throwsStateError,
      );
      final pause = view.prepareChange(
        requestId: 'pause',
        command: const AssistanceRuntimePause(),
      );
      expect(pause.senders, isNull);
    }
    final f = fixture();
    final view = readFixture(f);
    final setup = assistanceObject(
      assistanceObject(assistanceObject(f['initial'])['view'])['senderSetup'],
    );
    final foreign = AssistanceRuntimeSenderSetup.fromJson(
      setup,
      runtimeScope(),
    );
    expect(
      () => view.prepareChange(
        requestId: 'foreign',
        command: AssistanceRuntimeConfigure(fixtureConfiguration(f)),
        reviewedSenders: foreign.choices,
      ),
      throwsStateError,
    );
  });

  test(
    'paged reads carry typed cursors and reject a non-advancing response',
    () async {
      final f = fixture();
      final functions = RuntimeTestFunctions()..response = f['initial'];
      final repository = EventAssistanceRuntimeRepository(
        functions,
        FakeFirebaseFirestore(),
      );
      final cursors = {AssistanceMessageRoute.catchEventRcs: 'page-1'};
      await repository.fetchSenderPage(fixtureScope(f), cursors: cursors);
      expect(functions.calls.single.input, {
        'context': fixtureScope(f).context,
        'senderCursors': {'catchEventRcs': 'page-1'},
      });
      final setup = AssistanceRuntimeSenderSetup.fromJson({
        'choices': [],
        'nextCursors': {'catchEventRcs': 'page-1'},
      }, fixtureScope(f));
      expect(() => setup.requireAdvancing(cursors), throwsFormatException);
      expect(() => setup.nextCursors.clear(), throwsUnsupportedError);
    },
  );

  test('an older response leaves sender discovery unknown', () {
    expect(runtimeView().senderSetup, isNull);
  });
}
