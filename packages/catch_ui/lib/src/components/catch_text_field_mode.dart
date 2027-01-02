import 'package:catch_ui/src/components/catch_text_field.dart';

/// What a [CatchTextField] is for, which decides its keyboard, its capitals and
/// what the phone offers to fill in.
enum CatchTextFieldMode {
  /// Words: a title, a note. Sentences start with a capital.
  sentence,

  /// The name of a person or a place. Every word starts with a capital.
  name,

  /// The person's own first name, which the phone can fill in. Its keyboard
  /// goes on to the next field.
  firstName,

  /// The person's own last name, the same way.
  lastName,

  /// An email address.
  email,

  /// A web address.
  web,

  /// A name on a social app, after an "@".
  handle,

  /// A flight number, a car's plate: letters turn into capitals as they are
  /// typed, and nothing is corrected.
  capitals,

  /// A long number that is a name, such as an account's: only its keyboard
  /// differs. A number that counts something is a `CatchNumberField`.
  digits,

  /// A phone number kept as it is typed, such as a front desk's with its
  /// extension. A number the app calls or writes to is a phone number field.
  dial,

  /// A code, exactly as typed.
  code,

  /// A password or an access key: as typed, and hidden behind dots.
  secret,
}
