import 'package:flutter/widgets.dart';

abstract final class OnboardingFormKeys {
  static const next = ValueKey<String>('onboarding-next');
  static const skip = ValueKey<String>('onboarding-skip');
  static const firstName = ValueKey<String>('onboarding-first-name');
  static const lastName = ValueKey<String>('onboarding-last-name');
  static const dateOfBirth = ValueKey<String>('onboarding-date-of-birth');
  static const gender = ValueKey<String>('onboarding-gender');
  static const interestedIn = ValueKey<String>('onboarding-interested-in');
  static const aboutYou = ValueKey<String>('onboarding-about-you');
  static const instagram = ValueKey<String>('onboarding-instagram');
  static const formats = ValueKey<String>('onboarding-formats');
  static const freeTimes = ValueKey<String>('onboarding-free-times');
  static const city = ValueKey<String>('onboarding-city');
  static const ticketReminders = ValueKey<String>(
    'onboarding-ticket-reminders',
  );
  static const followedOrganizerUpdates = ValueKey<String>(
    'onboarding-followed-organizer-updates',
  );
  static const runningPace = ValueKey<String>('onboarding-running-pace');
  static const runningDistances = ValueKey<String>(
    'onboarding-running-distances',
  );
  static const runningReasons = ValueKey<String>('onboarding-running-reasons');
  static const runningTimes = ValueKey<String>('onboarding-running-times');
}
