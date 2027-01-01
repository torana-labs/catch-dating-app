import 'dart:async';

import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_profiles/domain/profile_readiness.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Whether a review or a message to a host has to wait for [profile] to be
/// finished. The one place that says they need a finished profile.
bool needsFinishedProfile(UserProfile? profile, {required DateTime now}) =>
    !(profile?.hasSocialReadyProfileOn(now) ?? false);

/// Opens what is left of an unfinished [profile], and then [from] again. True
/// when it did, and the press that asked for [reason] does nothing more.
bool finishProfileFirst(
  BuildContext context, {
  required UserProfile? profile,
  required DateTime now,
  required ProfileCompletionReason reason,
  required String from,
}) {
  if (!needsFinishedProfile(profile, now: now)) return false;
  unawaited(
    context.push(profileCompletionLocation(from: from, reason: reason)),
  );
  return true;
}
