import 'package:catch_insights/data/event_report_repository.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Functions functions;
  late EventReportRepository repository;

  setUp(() {
    functions = _Functions();
    repository = EventReportRepository(functions);
  });

  Future<EventReportFile> export(EventReport report) => repository.export(
    organizerId: 'org-1',
    eventId: 'event-1',
    report: report,
  );

  test(
    'asks for one report and returns the file as the server made it',
    () async {
      functions.respond = () => {
        'fileName': 'harbor-lane-run-2026-12-20-guests.csv',
        'csv': '\ufeffGuest\r\n',
        'rowCount': 0,
      };

      for (final report in EventReport.values) {
        final file = await export(report);

        expect(functions.name, 'exportEventReport');
        expect(functions.payload, {
          'organizerId': 'org-1',
          'eventId': 'event-1',
          'report': report.name,
        });
        expect(file.fileName, 'harbor-lane-run-2026-12-20-guests.csv');
        expect(file.csv, '\ufeffGuest\r\n');
      }
      expect(EventReport.values.map((report) => report.name), [
        'guests',
        'sales',
      ]);
    },
  );

  test('an event too big for one file says so, not to try again', () async {
    functions.respond = () => throw FirebaseFunctionsException(
      code: 'resource-exhausted',
      message: 'This event is too big.',
      details: const {'reason': 'event-report-too-large'},
    );

    final error = await _failure(export(EventReport.guests));

    expect(error.code, EventReportRepository.tooLargeCode);
    expect(
      appErrorMessage(error, l10n: AppLocalizationsEn()),
      AppLocalizationsEn().eventReportTooLarge,
    );
  });

  test(
    'the rate limit and an owner-only refusal keep their own words',
    () async {
      for (final (code, expected) in [
        ('resource-exhausted', 'too-many-requests'),
        ('permission-denied', 'permission-denied'),
      ]) {
        functions.respond = () =>
            throw FirebaseFunctionsException(code: code, message: 'No.');
        expect((await _failure(export(EventReport.sales))).code, expected);
      }
    },
  );

  test('an answer without a file is a failure', () async {
    functions.respond = () => {'fileName': 'guests.csv'};

    await expectLater(export(EventReport.guests), throwsA(isA<Object>()));
  });
}

Future<AppException> _failure(Future<Object?> call) async {
  try {
    await call;
  } on AppException catch (error) {
    return error;
  }
  throw StateError('The call did not fail.');
}

class _Functions extends Fake implements FirebaseFunctions {
  Object? Function() respond = () => null;
  Object? payload;
  String? name;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    this.name = name;
    return _Callable((value) {
      payload = value;
      return respond();
    });
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.respond);
  final Object? Function(Object?) respond;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result(respond(parameters) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
