import 'dart:async';

import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_profiles/domain/profile_readiness.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens what is left of an unfinished [profile], and then [from] again. True
/// when it did, and the press that asked for [reason] does nothing more.
///
/// The one place that says a review and a message to a host need a finished
/// profile.
bool finishProfileFirst(
  BuildContext context, {
  required UserProfile? profile,
  required DateTime now,
  required ProfileCompletionReason reason,
  required String from,
}) {
  if (profile?.hasSocialReadyProfileOn(now) ?? false) return false;
  unawaited(
    context.push(profileCompletionLocation(from: from, reason: reason)),
  );
  return true;
}
