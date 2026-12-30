import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_crm_summary.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_insights/data/host_today_preference_repository.dart';
import 'package:catch_insights/domain/host_today_preference.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/misc.dart';

const setupHostUid = 'host-1';

/// An organizer [setupHostUid] owns, with its page on the web or not.
Organizer setupOrganizer({bool pageLive = false, String owner = setupHostUid}) {
  final organizer = buildOrganizer(id: 'org-1', ownerUserId: owner);
  return pageLive
      ? organizer.copyWith(
          publicPage: OrganizerPublicPage.fromJson(const {
            'publishStatus': 'published',
            'indexStatus': 'index',
            'canonicalPath': '/organizers/stride-social',
          }),
        )
      : organizer;
}

HostCrmSummary setupPeople(int count) => HostCrmSummary(
  organizerId: 'org-1',
  contactCount: count,
  pastAttendeeCount: 0,
  repeatAttendeeCount: 0,
  linkedAccountCount: 0,
  importedContactCount: 0,
  whatsappOptInCount: 0,
  smsOptInCount: 0,
  // A new organizer's directory says so until its history is worked out.
  truncated: true,
  inAppReadiness: HostCrmChannelReadiness.currentEventOnly,
  whatsappReadiness: HostCrmChannelReadiness.providerSetupRequired,
  smsReadiness: HostCrmChannelReadiness.providerAndDltSetupRequired,
);

/// The device's answers, kept in memory.
class SetupPreferences implements HostTodayPreferenceRepository {
  SetupPreferences({this.failed = false});

  final bool failed;
  final saved = <HostTodayPreferenceScope, HostTodayPreference>{};

  @override
  Future<HostTodayPreference> load(HostTodayPreferenceScope scope) async =>
      failed
      ? throw const FormatException('unreadable')
      : saved[scope] ?? const HostTodayPreference.unanswered();

  @override
  Future<void> save(
    HostTodayPreferenceScope scope,
    HostTodayPreference preference,
  ) async => saved[scope] = preference;
}

/// The reads behind the setup steps: [people] in the directory and whether a
/// practice event was finished.
List<Override> setupOverrides({
  SetupPreferences? preferences,
  Future<HostCrmSummary> Function()? people,
  Stream<bool> Function()? practiced,
}) => [
  hostTodayPreferenceRepositoryProvider.overrideWithValue(
    preferences ?? SetupPreferences(),
  ),
  hostCrmSummaryProvider(
    'org-1',
  ).overrideWith((ref) => people?.call() ?? Future.value(setupPeople(0))),
  hostTodayPracticeDoneProvider(
    'org-1',
  ).overrideWith((ref) => practiced?.call() ?? Stream.value(false)),
];
