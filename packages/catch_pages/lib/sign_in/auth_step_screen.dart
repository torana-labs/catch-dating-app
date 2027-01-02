import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The one terms line under the phone field, with Terms and Privacy policy
/// linked inline. A document with no configured address reads as plain text.
class AuthLegalText extends StatelessWidget {
  const AuthLegalText({
    super.key,
    required this.termsUri,
    required this.privacyUri,
    required this.onOpen,
  });

  final Uri? termsUri;
  final Uri? privacyUri;
  final ValueChanged<Uri> onOpen;

  // Private-use characters stand in for the links while the localized line
  // is split around them.
  static const _termsMark = '\u{E000}';
  static const _privacyMark = '\u{E001}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    CatchLinkedTextPart link(String label, Uri? uri) =>
        CatchLinkedTextPart.link(
          label,
          onTap: uri == null ? null : () => onOpen(uri),
        );
    return CatchLinkedText(
      parts: CatchLinkedTextPart.fill(
        l10n.authLegalAgreementLinked(terms: _termsMark, privacy: _privacyMark),
        {
          _termsMark: link(l10n.authLegalTermsLink, termsUri),
          _privacyMark: link(l10n.authLegalPrivacyLink, privacyUri),
        },
      ),
    );
  }
}
