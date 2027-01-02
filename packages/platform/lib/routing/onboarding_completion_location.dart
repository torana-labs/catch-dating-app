import 'package:catch_platform/profile_completion_reason.dart';
import 'package:catch_platform/routing/route_contract.dart';

export 'package:catch_platform/profile_completion_reason.dart';

/// Query parameter holding the in-app location to return to after a detour.
const routeFromQueryParam = 'from';

/// Query parameter that tells onboarding why the user was sent there.
const onboardingIntentQueryParam = 'intent';
const completeProfileIntent = 'complete-profile';

/// Query parameter naming what the finished profile is for.
const profileCompletionReasonQueryParam = 'for';

/// The reason in [uri], or null when it names none.
ProfileCompletionReason? profileCompletionReasonFromUri(Uri uri) =>
    ProfileCompletionReason.values
        .asNameMap()[uri.queryParameters[profileCompletionReasonQueryParam]];

/// [from] when it is a relative in-app location, otherwise null.
String? sanitizeRouteFrom(String? from) {
  if (from == null || from.isEmpty || !from.startsWith('/')) return null;
  final uri = Uri.tryParse(from);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  return uri.toString();
}

/// Onboarding, opened to finish the profile, then back to [from].
String profileCompletionLocation({
  String? from,
  List<String>? eventRequirements,
  ProfileCompletionReason? reason,
}) {
  final safeFrom = sanitizeRouteFrom(from);
  return Uri(
    path: Routes.onboardingScreen.path,
    queryParameters: {
      onboardingIntentQueryParam: completeProfileIntent,
      if (eventRequirements != null)
        'eventRequirements': eventRequirements.join(','),
      if (reason != null) profileCompletionReasonQueryParam: reason.name,
      if (safeFrom != null &&
          Uri.parse(safeFrom).path != Routes.onboardingScreen.path)
        routeFromQueryParam: safeFrom,
    },
  ).toString();
}

/// Sign-in, then back to [from].
String signInLocation({String? from}) {
  final safeFrom = sanitizeRouteFrom(from);
  return Uri(
    path: Routes.authScreen.path,
    queryParameters: safeFrom == null ? null : {routeFromQueryParam: safeFrom},
  ).toString();
}
