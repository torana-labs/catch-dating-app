import 'package:catch_dating_app/auth/presentation/otp_step.dart';
import 'package:catch_dating_app/auth/presentation/phone_step.dart';
import 'package:catch_dating_app/pages/sign_in/auth_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The guest app's sign-in route: the phone step, then the code step, each
/// its own screen with a back top bar, its controls and a docked action.
class AuthScreen extends ConsumerWidget {
  const AuthScreen({
    super.key,
    this.initialPhoneNumber = '',
    this.initialOtpCode = '',
    this.initialResendSeconds,
  });

  final String initialPhoneNumber;
  final String initialOtpCode;
  final int? initialResendSeconds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(authControllerProvider.select((s) => s.step));
    return switch (step) {
      AuthStep.phone => PhoneStep(initialPhoneNumber: initialPhoneNumber),
      AuthStep.otp => OtpStep(
        initialCode: initialOtpCode,
        initialSecondsUntilResend: initialResendSeconds,
      ),
    };
  }
}
