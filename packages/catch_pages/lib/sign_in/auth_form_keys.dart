import 'package:flutter/widgets.dart';

abstract final class AuthFormKeys {
  static const headerAction = ValueKey('auth-header-action');
  static const hostPitch = ValueKey('auth-host-pitch');
  static const countryCode = ValueKey('auth-country-code');
  static const phoneField = ValueKey('auth-phone-field');
  static const phoneError = ValueKey('auth-phone-error');
  static const legal = ValueKey('auth-legal-notice');
  static const sendCode = ValueKey('auth-send-code');
  static const otpField = ValueKey('auth-otp-field');
  static const otpError = ValueKey('auth-otp-error');
  static const codeStatus = ValueKey('auth-code-status');
  static const resendOtp = ValueKey('auth-resend-otp');
  static const changeNumber = ValueKey('auth-change-number');
}
