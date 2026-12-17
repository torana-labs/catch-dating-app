import 'package:catch_dating_app/pages/sign_in/sign_in_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:flutter/widgets.dart';

/// The guest app's sign-in route: the shared one-screen sign-in, with Look
/// around first as its way out.
class AuthScreen extends StatelessWidget {
  const AuthScreen({
    super.key,
    this.initialPhoneNumber = '',
    this.initialOtpCode = '',
    this.initialResendSeconds,
    this.animateEntrance = true,
  });

  final String initialPhoneNumber;
  final String initialOtpCode;
  final int? initialResendSeconds;

  /// Off in captures, which want the settled screen.
  final bool animateEntrance;

  @override
  Widget build(BuildContext context) => SignInScreen(
    role: AppRole.consumer,
    initialPhoneNumber: initialPhoneNumber,
    initialOtpCode: initialOtpCode,
    initialResendSeconds: initialResendSeconds,
    animateEntrance: animateEntrance,
  );
}
