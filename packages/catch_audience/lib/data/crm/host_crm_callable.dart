import 'package:catch_platform/firebase/server_call.dart';
import 'package:cloud_functions/cloud_functions.dart';

Future<T> callHostCrm<T>(
  FirebaseFunctions functions, {
  required String name,
  required Map<String, Object?> payload,
  required String action,
  required T Function(Object?) parse,
}) =>
    functions.callServer(name, payload: payload, action: action, parse: parse);
