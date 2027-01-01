import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/phone/whole_phone_number.dart';

/// The whole number typed for someone on the team, or null while it is not
/// one. A pasted US or Canadian number may repeat the 1, which no number there
/// starts with.
String? staffPhoneNumber(PhoneParts phone) {
  final (:dialCode, :number) = phone;
  final repeats =
      dialCode == '+1' && number.length == 11 && number.startsWith('1');
  final whole = wholePhoneNumber(
    dialCode: dialCode,
    typed: repeats ? number.substring(1) : number,
  );
  return whole.isNotEmpty && emptyOrWholePhone(whole) ? whole : null;
}

/// The country code a team member's number most likely has: the one of the
/// organizer's own market, or null while the organizer is not read.
String? staffDialCode(Organizer? organizer) =>
    organizer == null ? null : marketForCityName(organizer.location).dialCode;
