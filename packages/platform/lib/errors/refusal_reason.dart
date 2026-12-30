import 'package:catch_platform/errors/backend_error_util.dart';

/// A refusal the server gives with a reason: something about the request or
/// what it is for has to change first. Every other code is a failure.
const _refusals = {
  'failed-precondition',
  'already-exists',
  'resource-exhausted',
  'aborted',
  'invalid-argument',
};

/// Words the server uses about its own records, which mean nothing to the
/// person reading. A sentence with one of them was written for us.
final _internalWords = RegExp(
  r'\b(?:reconcil\w*|revisions?|authority|scopes?|receipts?|projections?|'
  r'canonical|identity|provenance|manifests?|payloads?|schemas?|documents?|'
  r'stored|runtime|configur\w*|snapshots?|idempoten\w*|cohorts?|ledgers?|'
  r'bindings?|immutable|sources?|callable|endpoints?|cursors?|evidence|ids?|'
  r'invalid|malformed|precondition|tokens?|vocabulary|atomic|actor|episodes?|'
  r'proof|generation|hash\w*|integers?|booleans?|arrays?|objects?|fields?|'
  r'values?|null|undefined|parameters?|parsed?|webhooks?|sandbox|inventory|'
  r'constraints?|state|preflight)\b',
  caseSensitive: false,
);

/// Code rather than prose: `someName`, `some_name`, braces.
final _code = RegExp(r'\b[a-z]+[A-Z]|[_{}<>[\]`]');
final _sentence = RegExp('^[A-Z0-9"“\'].*[.!?]["”]?\$', dotAll: true);

/// Whether the server refused [error] and could be asked again only once
/// something changes.
bool isRefusal(Object error) =>
    _refusals.contains(backendCallableErrorIdentity(error)?.code);

/// Why the server refused, in its own words, when they were written for the
/// person reading. Null for a failure, and for a refusal worded for us.
String? refusalReason(Object error) {
  if (!isRefusal(error)) return null;
  final message = backendCallableErrorIdentity(error)?.message?.trim() ?? '';
  final readable =
      message.length <= 240 &&
      _sentence.hasMatch(message) &&
      !_internalWords.hasMatch(message) &&
      !_code.hasMatch(message);
  return readable ? message : null;
}
