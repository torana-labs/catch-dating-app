import 'package:flutter/foundation.dart';

/// How an owner shows that the page they imported is theirs.
enum OrganizerProofMethod {
  /// Sending a code to Catch from the imported Instagram account.
  instagramMessage,

  /// Putting a code in the imported Luma calendar's description.
  lumaDescription;

  static OrganizerProofMethod? fromWire(Object? value) => switch (value) {
    'instagramMessage' => instagramMessage,
    'lumaDescription' => lumaDescription,
    _ => null,
  };
}

/// One way that works for this page now, with the account or calendar the
/// proof has to come from: an Instagram username, or a Luma address.
@immutable
class OrganizerProofOption {
  const OrganizerProofOption({required this.method, required this.target});

  final OrganizerProofMethod method;
  final String target;

  @override
  bool operator ==(Object other) =>
      other is OrganizerProofOption &&
      other.method == method &&
      other.target == target;

  @override
  int get hashCode => Object.hash(method, target);
}

/// The ways an owner can prove their page. Empty while none is switched on.
@immutable
class OrganizerProofOptions {
  const OrganizerProofOptions({
    required this.options,
    required this.catchInstagramHandle,
  });

  factory OrganizerProofOptions.fromCallableData(Object? data) {
    final map = data is Map ? data : const <Object?, Object?>{};
    final methods = map['methods'];
    return OrganizerProofOptions(
      catchInstagramHandle: _text(map['catchInstagramHandle']),
      options: [
        if (methods is List)
          for (final item in methods.whereType<Map<Object?, Object?>>())
            if ((
                  OrganizerProofMethod.fromWire(item['method']),
                  _text(item['proofTarget']),
                )
                case (final method?, final target?)
                when item['available'] == true)
              OrganizerProofOption(method: method, target: target),
      ],
    );
  }

  final List<OrganizerProofOption> options;

  /// The account an Instagram code goes to.
  final String? catchInstagramHandle;
}

/// A code the owner was given, and where to put it.
@immutable
class OrganizerProofAttempt {
  const OrganizerProofAttempt({
    required this.id,
    required this.method,
    required this.proofText,
    required this.target,
    required this.catchInstagramHandle,
    required this.expiresAt,
  });

  factory OrganizerProofAttempt.fromCallableData(Object? data) {
    final map = data is Map ? data : const <Object?, Object?>{};
    final id = _text(map['attemptId']);
    final method = OrganizerProofMethod.fromWire(map['method']);
    final proofText = _text(map['proofText']);
    final target = _text(map['proofTarget']);
    final expiresAt = DateTime.tryParse(_text(map['expiresAt']) ?? '');
    if (id == null ||
        method == null ||
        proofText == null ||
        target == null ||
        expiresAt == null) {
      throw StateError('startOrganizerClaimVerification response was invalid.');
    }
    return OrganizerProofAttempt(
      id: id,
      method: method,
      proofText: proofText,
      target: target,
      catchInstagramHandle: _text(map['catchInstagramHandle']),
      expiresAt: expiresAt,
    );
  }

  final String id;
  final OrganizerProofMethod method;

  /// What to send or paste, exactly.
  final String proofText;
  final String target;
  final String? catchInstagramHandle;
  final DateTime expiresAt;
}

enum OrganizerProofStatus {
  waiting,
  verified,
  expired,

  /// The page changed since this code was made, so it cannot finish the proof.
  closed,
}

/// Why the last try did not count.
enum OrganizerProofRejection {
  /// The message came from another Instagram account.
  wrongSender,

  /// The code was not there, or did not match.
  codeNotFound,

  /// The Luma calendar could not be read.
  pageUnavailable;

  static OrganizerProofRejection? fromWire(Object? value) => switch (value) {
    'wrongSender' => wrongSender,
    'codeNotFound' => codeNotFound,
    'pageUnavailable' => pageUnavailable,
    _ => null,
  };
}

/// Where a proof stands.
@immutable
class OrganizerProofProgress {
  const OrganizerProofProgress(this.status, [this.rejection]);

  /// The answer to a check, or the attempt's own record. A status this
  /// version does not know keeps waiting.
  factory OrganizerProofProgress.fromWire(Object? status, Object? rejection) =>
      OrganizerProofProgress(switch (status) {
        'verified' => OrganizerProofStatus.verified,
        'expired' || 'superseded' => OrganizerProofStatus.expired,
        'claimUnavailable' => OrganizerProofStatus.closed,
        _ => OrganizerProofStatus.waiting,
      }, OrganizerProofRejection.fromWire(rejection));

  static const waiting = OrganizerProofProgress(OrganizerProofStatus.waiting);

  final OrganizerProofStatus status;
  final OrganizerProofRejection? rejection;

  @override
  bool operator ==(Object other) =>
      other is OrganizerProofProgress &&
      other.status == status &&
      other.rejection == rejection;

  @override
  int get hashCode => Object.hash(status, rejection);
}

String? _text(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
