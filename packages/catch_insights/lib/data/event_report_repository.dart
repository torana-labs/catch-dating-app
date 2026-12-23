import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show ExportEventReportCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_report_repository.g.dart';

/// The two files the server makes about one event. An organizer's team may
/// have [guests]; [sales] are the owner's alone.
enum EventReport { guests, sales }

/// A CSV file as the server made it, ready to share.
typedef EventReportFile = ({String fileName, String csv});

/// Reads an event's reports as files. The server counts, names and totals;
/// the app adds nothing.
class EventReportRepository {
  const EventReportRepository(this._functions);

  /// The code of the failure when an event has too many rows for one file.
  /// It is also the server's `reason`.
  static const tooLargeCode = 'event-report-too-large';

  static const _callable = 'exportEventReport';

  final FirebaseFunctions _functions;

  Future<EventReportFile> export({
    required String organizerId,
    required String eventId,
    required EventReport report,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(
            _callable,
            options: HttpsCallableOptions(
              timeout: const Duration(seconds: 120),
            ),
          )
          .call<Object?>(
            ExportEventReportCallableRequest(
              organizerId: organizerId,
              eventId: eventId,
              report: report.name,
            ).toJson(),
          );
      if (result.data case {
        'fileName': final String fileName,
        'csv': final String csv,
      }) {
        return (fileName: fileName, csv: csv);
      }
      throw const FormatException('Invalid event report response.');
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'export an event report',
      resource: _callable,
    ),
    mapper: _exportError,
  );

  static AppException? _exportError(
    Object error,
    StackTrace stackTrace,
    BackendErrorContext context,
  ) {
    final details = backendCallableErrorDetails(
      error,
      code: 'resource-exhausted',
    );
    if (details case {'reason': tooLargeCode}) {
      return BackendOperationException(
        code: tooLargeCode,
        message: backendCallableErrorIdentity(error)?.message ?? tooLargeCode,
        cause: error,
        stackTrace: stackTrace,
        context: context,
      );
    }
    return mapMissingCallableAsUnavailable(error, stackTrace, context);
  }
}

@riverpod
EventReportRepository eventReportRepository(Ref ref) =>
    EventReportRepository(ref.watch(firebaseFunctionsProvider));
