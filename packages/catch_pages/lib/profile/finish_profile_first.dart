import 'dart:async';

import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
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
///
/// It waits until the profile is read: pressed before, a finished guest would
/// be sent to the setup. One that can't be read does not hold the guest back;
/// the server refuses what needs more.
Future<bool> finishProfileFirst(
  BuildContext context, {
  required Future<UserProfile?> profile,
  required DateTime now,
  required ProfileCompletionReason reason,
  required String from,
}) async {
  final UserProfile? read;
  try {
    read = await profile.timeout(CachePolicies.defaultFirstLoad);
  } on Object {
    return false;
  }
  if (!needsFinishedProfile(read, now: now)) return false;
  // Left meanwhile, or pressed twice and already open.
  if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
    return true;
  }
  unawaited(
    context.push(profileCompletionLocation(from: from, reason: reason)),
  );
  return true;
}

/// Opens what an event's chat still asks of a guest. Who came through a form
/// ([hasForm]) only has to check it, in Your forms; everybody else sets their
/// profile up and then returns to [from].
Future<void> openProfileToFinish(
  BuildContext context, {
  required Future<bool> hasForm,
  required String from,
}) async {
  final target = await hasForm
      ? Routes.formProfilesScreen.path
      : profileCompletionLocation(from: from);
  // Left meanwhile, or pressed twice and already open.
  if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) return;
  unawaited(context.push(target));
}
