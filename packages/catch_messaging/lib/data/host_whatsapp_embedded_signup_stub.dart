import 'package:catch_audience/audience.dart';

bool get hostWhatsappEmbeddedSignupSupported => false;

Future<HostWhatsappSignupResult?> startHostWhatsappEmbeddedSignup(
  HostWhatsappEmbeddedSignupConfig config,
) => Future.error(
  UnsupportedError(
    'WhatsApp Embedded Signup is available on the Host web app.',
  ),
);
