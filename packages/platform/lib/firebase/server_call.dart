import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// A Cloud Function call with its failure named, said once for every
/// repository.
extension ServerCall on FirebaseFunctions {
  /// Calls [name] with [payload] and reads the answer with [parse].
  ///
  /// A failure, one of [parse]'s included, says that [action] failed on
  /// [resource]. Error reports are grouped by the two, so an old call keeps its
  /// words. Null takes [name] as the resource.
  Future<T> callServer<T>(
    String name, {
    Object? payload,
    required String action,
    String? resource,
    required T Function(Object? data) parse,
    HttpsCallableOptions? options,
    BackendErrorMapper? mapper,
  }) => withBackendErrorContext(
    () async {
      final result = await httpsCallable(
        name,
        options: options,
      ).call<Object?>(payload);
      return parse(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: resource ?? name,
    ),
    mapper: mapper,
  );

  /// The same for a command whose answer says nothing to read.
  Future<void> tellServer(
    String name, {
    Object? payload,
    required String action,
    String? resource,
    HttpsCallableOptions? options,
    BackendErrorMapper? mapper,
  }) => callServer<void>(
    name,
    payload: payload,
    action: action,
    resource: resource,
    parse: (_) {},
    options: options,
    mapper: mapper,
  );
}
