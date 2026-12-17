import 'package:catch_dating_app/pages/sign_in/sign_in_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:flutter/widgets.dart';

/// The Host app's sign-in route: the shared one-screen sign-in, with the
/// wordmark's host line and the guest app's link as its way out.
class HostSignInScreen extends StatelessWidget {
  const HostSignInScreen({
    super.key,
    this.initialPhoneNumber = '',
    this.initialOtpCode = '',
    this.initialResendSeconds,
    this.animateEntrance = true,
  });

  final String initialPhoneNumber;

  /// Seeds the code step, for previews and tests.
  final String initialOtpCode;
  final int? initialResendSeconds;

  /// Off in captures, which want the settled screen.
  final bool animateEntrance;

  @override
  Widget build(BuildContext context) => SignInScreen(
    role: AppRole.host,
    initialPhoneNumber: initialPhoneNumber,
    initialOtpCode: initialOtpCode,
    initialResendSeconds: initialResendSeconds,
    animateEntrance: animateEntrance,
  );
}
