import 'package:catch_ui/src/components/catch_text_field.dart';

/// What a [CatchTextField] is for, which decides its keyboard, its capitals and
/// what the phone offers to fill in.
enum CatchTextFieldMode {
  /// Words: a title, a note. Sentences start with a capital.
  sentence,

  /// The name of a person or a place. Every word starts with a capital.
  name,

  /// An email address.
  email,

  /// A web address.
  web,

  /// A name on a social app, after an "@".
  handle,

  /// A code or a password, exactly as typed.
  code,
}
