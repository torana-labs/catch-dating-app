import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// The typed fields about a person whose length the server limits.
enum HostPersonField { name, email, note }

final hostPersonLimits = <Object, CatchFieldLimits>{
  HostPersonField.name: CatchContractConstraints
      .createOrganizerContactCallablePayloadDisplayName
      .limits,
  HostPersonField.email: CatchContractConstraints
      .createOrganizerContactCallablePayloadEmail
      .limits
      .whenGiven,
  HostPersonField.note: CatchContractConstraints
      .createOrganizerContactCallablePayloadInitialNote
      .limits
      .whenGiven,
};

/// What the host typed about a person, and what of it is sent: the name
/// trimmed, the mobile number with its country code, the email lower-cased,
/// and a blank field left out.
@immutable
class HostPersonDraft {
  const HostPersonDraft({
    required this.name,
    required this.phone,
    required this.email,
    this.note = '',
  });

  /// Opens on what is stored about someone; nothing, for somebody new.
  factory HostPersonDraft.of({String? name, String? phone, String? email}) =>
      HostPersonDraft(
        name: name ?? '',
        phone:
            splitPhoneNumber(phone ?? '') ??
            (dialCode: defaultCountryMarket.dialCode, number: phone ?? ''),
        email: email ?? '',
      );

  final String name;
  final PhoneParts phone;
  final String email;
  final String note;

  HostPersonDraft copyWith({
    String? name,
    PhoneParts? phone,
    String? email,
    String? note,
  }) => HostPersonDraft(
    name: name ?? this.name,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    note: note ?? this.note,
  );

  String get sentName => name.trim();

  /// A number pasted whole repeats its country code, and one typed as at home
  /// may start with the 0 that is left out from abroad.
  String? get sentPhone {
    final (:dialCode, :number) = phone;
    return _textOrNull(
      programPhoneNumber(
        dialCode: dialCode,
        typed: switch (dialCode) {
          // No area code there starts with 1.
          '+1' when number.length == 11 && number.startsWith('1') =>
            number.substring(1),
          '+44' when number.length == 12 && number.startsWith('44') =>
            number.substring(2),
          '+44' when number.startsWith('0') => number.substring(1),
          _ => number,
        },
      ),
    );
  }

  String? get sentEmail => _textOrNull(email)?.toLowerCase();
  String? get sentNote => _textOrNull(note);

  /// Adding someone takes at least one way to reach them.
  bool get reachable => sentPhone != null || sentEmail != null;

  bool get nameReady => sentName.isNotEmpty;

  /// A blank number is fine; a typed one must be whole.
  bool get phoneReady => programPhoneReady(sentPhone ?? '');

  /// A blank email is fine; a typed one must look like an address.
  bool get emailReady => switch (sentEmail) {
    final email? => _email.hasMatch(email),
    null => true,
  };
}

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? _textOrNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
