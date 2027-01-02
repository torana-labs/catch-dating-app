import 'package:catch_messaging/domain/suvbot_action_item.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show RequestSuvbotDemoOperationCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:catch_messaging/domain/suvbot_identity.dart';

part 'suvbot_repository.g.dart';

/// Typed response for `listSuvbotDemoActions`.
///
/// Validated by `test/architecture/callable_dto_contracts_test.dart` against
/// `contracts/callable_responses/list_suvbot_demo_actions_response.schema.json`.
final class ListSuvbotDemoActionsCallableResponse {
  const ListSuvbotDemoActionsCallableResponse({required this.actions});

  factory ListSuvbotDemoActionsCallableResponse.fromCallableData(Object? data) {
    if (data case final Map<Object?, Object?> map) {
      final actions = map['actions'];
      if (actions is List<Object?>) {
        return ListSuvbotDemoActionsCallableResponse(
          actions: actions
              .map(SuvbotActionItem.fromCallableData)
              .toList(growable: false),
        );
      }
    }

    throw StateError('listSuvbotDemoActions response was malformed.');
  }

  final List<SuvbotActionItem> actions;
}

class SuvbotRepository {
  const SuvbotRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<List<SuvbotActionItem>> fetchActions() => _functions.callServer(
    'listSuvbotDemoActions',
    action: 'load Suvbot controls',
    resource: 'demoOpsRequests',
    parse: (data) =>
        ListSuvbotDemoActionsCallableResponse.fromCallableData(data).actions,
  );

  Future<void> requestAction({required String actionId, String? text}) =>
      _functions.tellServer(
        'requestSuvbotDemoOperation',
        payload: RequestSuvbotDemoOperationCallableRequest(
          action: actionId,
          text: text,
        ).toJson(),
        action: 'ask Suvbot',
        resource: 'demoOpsRequests',
      );
}

@riverpod
SuvbotRepository suvbotRepository(Ref ref) =>
    SuvbotRepository(ref.watch(firebaseFunctionsProvider));

@riverpod
Future<List<SuvbotActionItem>> suvbotActions(Ref ref) =>
    ref.watch(suvbotRepositoryProvider).fetchActions();
