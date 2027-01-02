import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens the answer at [target] of [entries] in place of the one on show.
void openHostResponseStep(
  BuildContext context,
  HostResponsesQueue queue,
  List<HostFormInboxEntry> entries,
  int target,
) {
  final entry = entries[target];
  final next = HostResponsesQueue(
    request: queue.request,
    entryId: entry.entryId,
    index: target,
    sortTab: queue.sortTab,
  );
  if (entry.application case final application?) {
    context.pushReplacementNamed(
      Routes.hostApplicationDetailScreen.name,
      pathParameters: {'applicationId': application.applicationId},
      queryParameters: {'organizerId': queue.request.organizerId},
      extra: next,
    );
  } else if (entry.response case final response?) {
    context.pushReplacementNamed(
      Routes.hostFormResponseDetailScreen.name,
      pathParameters: {'responseId': response.responseId},
      queryParameters: {'organizerId': queue.request.organizerId},
      extra: next,
    );
  }
}
