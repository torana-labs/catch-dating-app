// Empty, loading and failed states of People and messages: each entry draws the route's own
// screen with one read still waiting, refused, or answered with nothing.

import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/compose_controller.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/messages_controller.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_groups_controller.dart';
import 'package:catch_host_app/people/messages_screen.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_host_app/people/sends/sends_controller.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_host_app/people/widgets/removed_people_sheet.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';

final _organizerId = peopleOrganizer.id;
final _failure = StateError('The read was refused');

List<Object> _scope([HostPeopleOrganizer? organizer]) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  for (final id in [null, _organizerId])
    hostPeopleOrganizerProvider(
      id,
    ).overrideWithValue(organizer ?? peopleOrganizerScope),
];

List<Object> _people(
  HostPeopleState state, {
  HostPeopleDuplicateSummary duplicates = const HostPeopleDuplicateSummary(
    openCount: 0,
    markedCount: 0,
    atLeast: false,
  ),
}) => [
  ..._scope(),
  hostPeopleControllerProvider(
    HostPeopleRequest(organizerId: _organizerId),
  ).overrideWithValue(state),
  hostPeopleDuplicateSummaryProvider(
    _organizerId,
  ).overrideWithValue(duplicates),
];

List<Object> _person(HostPersonState state) => [
  ..._scope(),
  hostPersonControllerProvider(_organizerId, 'rk').overrideWithValue(state),
];

List<Object> _savedGroup(HostSavedGroupState state) => [
  ..._scope(),
  hostSavedGroupControllerProvider(
    _organizerId,
    'trivia',
  ).overrideWithValue(state),
];

List<Object> _duplicates(HostDuplicatesState state) => [
  ..._scope(),
  for (final view in HostDuplicatesView.values)
    hostDuplicatesControllerProvider(
      _organizerId,
      view,
    ).overrideWithValue(state),
];

List<Object> _messages(HostMessagesState state) => [
  ..._scope(),
  hostMessagesControllerProvider(
    HostMessagesRequest(
      organizerId: _organizerId,
      day: DateTime(peopleNow.year, peopleNow.month, peopleNow.day),
    ),
  ).overrideWithValue(state),
];

const _selection = 'uid:zm';

List<Object> _conversation(HostConversationState state) => [
  ..._scope(),
  hostConversationControllerProvider(
    HostConversationRequest(
      organizerId: _organizerId,
      selection: _selection,
      scope: const HostInboxScope.general(),
    ),
  ).overrideWithValue(state),
];

HostMessagesScreen _conversationScreen() => HostMessagesScreen(
  now: peopleNow,
  threadId: _selection,
  threadScope: const HostInboxScope.general(),
);

const _unsentGroup = '${hostGroupThreadPrefix}event:supper:guests';

List<Object> _groupThread(HostGroupThreads threads) => [
  ..._scope(),
  hostGroupThreadsProvider(_organizerId).overrideWithValue(threads),
];

HostMessagesScreen _groupThreadScreen() =>
    HostMessagesScreen(now: peopleNow, threadId: _unsentGroup);

List<Object> _compose(HostComposeState state) => [
  ..._scope(),
  hostComposeControllerProvider(
    HostComposeRequest(organizerId: _organizerId, now: peopleNow),
  ).overrideWithValue(state),
];

List<Object> _sends(HostSendsState state) => [
  ..._scope(),
  hostSendsControllerProvider(
    HostSendsRequest(organizerId: _organizerId, now: peopleNow),
  ).overrideWithValue(state),
];

const _nothingSent = HostSendsState(
  history: LivePages(items: [], hasMore: false),
  historyStatus: HostSendsReadStatus.ready,
  tasks: LivePages(items: [], hasMore: false),
  tasksStatus: HostSendsReadStatus.ready,
);

/// The new campaign form, with a template that carries an event's invite.
List<Object> _campaign({
  required AsyncValue<HostSavedAudienceSummaryPage> groups,
  AsyncValue<List<Event>> events = const AsyncData([]),
}) => [
  ..._sends(sendsState),
  hostAllSavedAudienceSummariesProvider(_organizerId).overrideWithValue(groups),
  watchEventsForOrganizerProvider(_organizerId).overrideWithValue(events),
  hostMessagingSetupProvider(_organizerId).overrideWithValue(
    AsyncData(
      HostMessagingSetup(
        organizerId: _organizerId,
        providerConfigured: true,
        embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
          appId: 'app-id',
          configId: 'config-id',
          graphVersion: 'v24.0',
        ),
        connection: const HostWhatsappConnection(
          connectionId: 'connection-1',
          status: 'active',
          displayPhoneNumber: '+91 98000 00000',
          verifiedName: 'Lantern Lane',
          qualityRating: 'GREEN',
          messagingLimitTier: 'TIER_1K',
          templateSyncStatus: 'ready',
          webhookStatus: 'healthy',
          testStatus: 'verified',
          revision: 1,
        ),
        templates: const [
          HostWhatsappTemplate(
            templateId: 'template-1',
            name: 'event_invite',
            language: 'en_US',
            category: 'MARKETING',
            status: 'APPROVED',
            variableNames: ['invite_url'],
            hasMediaHeader: false,
            buttonKinds: [],
          ),
        ],
      ),
    ),
  ),
];

HostSendsScreen _campaignScreen() =>
    HostSendsScreen(now: peopleNow, initialSavedAudienceId: 'trivia');

Widget _removed({HostRemovedPeople? removed, bool failed = false}) =>
    HostRemovedPeopleSheet(
      removed: removed,
      failed: failed,
      restoring: false,
      onRestore: (_) {},
      onRetry: () {},
    );

/// Somebody who never came, wrote or called.
HostPersonState _quietPerson() => HostPersonState(
  status: HostPersonStatus.ready,
  detail: peopleDetail(events: const [], nights: 0, tags: const []),
  history: const HostPersonHistory(status: HostPersonHistoryStatus.ready),
);

final peopleStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_people_search_no_match',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _people(peopleState(search: 'Kabir', people: const [])),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_filters_no_match',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _people(peopleFilteredState(people: const [])),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_filters_still_looking',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _people(
      peopleFilteredState(people: const [], canLoadMore: true),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_no_organizer',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      const HostPeopleOrganizer(
        scope: HostPeopleScope.noOrganizer,
        uid: 'host',
      ),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_signed_out',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      const HostPeopleOrganizer(scope: HostPeopleScope.signedOut),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_organizer_loading',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      const HostPeopleOrganizer(scope: HostPeopleScope.loading),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_organizer_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      HostPeopleOrganizer(scope: HostPeopleScope.error, error: _failure),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_wide_nobody_picked',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _people(peopleFilteredState(people: const [])),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_wide_loading',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _people(
      const HostPeopleState(status: HostPeopleStatus.loading),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_wide_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _people(
      HostPeopleState(status: HostPeopleStatus.error, error: _failure),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_wide_empty',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _people(
      const HostPeopleState(status: HostPeopleStatus.ready),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_duplicates_row_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _people(
      peopleState(),
      duplicates: const HostPeopleDuplicateSummary.failed(),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_removed_sheet_empty',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _removed(
      removed: const HostRemovedPeople(people: [], truncated: false),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_people_removed_sheet_loading',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _removed(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_removed_sheet_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _removed(failed: true),
  ),
  ScreenCaptureEntry(
    id: 'host_person_quiet',
    routeIds: const <String>['hostCustomerDetailScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _person(_quietPerson()),
    builder: (context) => hostPersonCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_person_parts_loading',
    routeIds: const <String>['hostCustomerDetailScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _person(
      HostPersonState(
        status: HostPersonStatus.ready,
        detail: peopleDetail(),
        callsLoading: true,
      ),
    ),
    builder: (context) => hostPersonCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_person_parts_error',
    routeIds: const <String>['hostCustomerDetailScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _person(
      HostPersonState(
        status: HostPersonStatus.ready,
        detail: peopleDetail(),
        history: const HostPersonHistory(status: HostPersonHistoryStatus.error),
        callsFailed: true,
      ),
    ),
    builder: (context) => hostPersonCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_saved_group_picked_empty',
    routeIds: const <String>['hostSavedAudienceDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _savedGroup(
      HostSavedGroupState(
        status: HostSavedGroupStatus.ready,
        audience: handPickedGroupAudience(0),
        members: const [],
      ),
    ),
    builder: (context) => hostSavedGroupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_saved_group_picked_error',
    routeIds: const <String>['hostSavedAudienceDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _savedGroup(
      HostSavedGroupState(
        status: HostSavedGroupStatus.ready,
        audience: handPickedGroupAudience(40),
        membersFailed: true,
      ),
    ),
    builder: (context) => hostSavedGroupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_saved_group_rules_empty',
    routeIds: const <String>['hostSavedAudienceDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _savedGroup(
      HostSavedGroupState(
        status: HostSavedGroupStatus.ready,
        audience: savedGroupAudience,
        preview: HostSavedAudiencePreview(
          audience: savedGroupAudience,
          matchCount: 0,
          reachSummary: const HostAudienceReachSummary(
            inCatch: 0,
            automatic: 0,
            byHand: 0,
            unavailable: 0,
          ),
          sample: const [],
          evaluatedAt: DateTime(2026, 10, 27),
        ),
      ),
    ),
    builder: (context) => hostSavedGroupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_duplicates_marked_empty',
    routeIds: const <String>['hostPeopleDuplicatesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _duplicates(
      const HostDuplicatesState(
        status: HostDuplicatesStatus.ready,
        view: HostDuplicatesView.markedDifferent,
        openCount: 2,
        markedCount: 1,
      ),
    ),
    builder: (context) => HostPeopleDuplicatesScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_unread_clear',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(
      const HostMessagesState(
        status: HostMessagesStatus.ready,
        filter: HostMessagesFilter.unread,
      ),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_search_no_match',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(
      const HostMessagesState(
        status: HostMessagesStatus.ready,
        query: 'supper',
      ),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_filters_no_match',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(
      const HostMessagesState(
        status: HostMessagesStatus.ready,
        filter: HostMessagesFilter.tonight,
      ),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_still_looking',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(
      const HostMessagesState(
        status: HostMessagesStatus.ready,
        partial: true,
        moreCatch: HostMessagesMore.more,
      ),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_program_locked',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(
      const HostMessagesState(
        status: HostMessagesStatus.ready,
        scope: HostInboxScope.program('winter'),
        program: HostMessagesProgram(title: 'Winter retreat'),
      ),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_wide_nothing_picked',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _messages(messagesState()),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_conversation_locked',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _conversation(
      const HostConversationState(
        status: HostConversationStatus.program,
        programTitle: 'Winter retreat',
      ),
    ),
    builder: (context) => _conversationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_conversation_gone',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _conversation(
      const HostConversationState(status: HostConversationStatus.unavailable),
    ),
    builder: (context) => _conversationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_conversation_loading',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _conversation(
      const HostConversationState(status: HostConversationStatus.loading),
    ),
    builder: (context) => _conversationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_conversation_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _conversation(
      HostConversationState(
        status: HostConversationStatus.error,
        error: _failure,
      ),
    ),
    builder: (context) => _conversationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_group_thread_empty',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _groupThread(const HostGroupThreads()),
    builder: (context) => _groupThreadScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_group_thread_loading',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _groupThread(const HostGroupThreads(loading: true)),
    builder: (context) => _groupThreadScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_group_thread_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _groupThread(
      HostGroupThreads(failed: true, error: _failure),
    ),
    builder: (context) => _groupThreadScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_compose_no_recipients',
    routeIds: const <String>['hostNewMessageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _compose(
      HostComposeState(
        status: HostComposeStatus.ready,
        events: [composeEvent],
        event: composeEvent,
      ),
    ),
    builder: (context) => hostComposeCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_send_chooser_no_event',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sends(
      const HostSendsState(
        tasks: LivePages(items: [], hasMore: false),
        tasksStatus: HostSendsReadStatus.ready,
        setupStatus: HostSendsReadStatus.ready,
        quota: 2,
        quotaStatus: HostSendsReadStatus.ready,
        announcement: HostSendsAnnouncement(
          status: HostSendsAnnouncementStatus.noEvent,
        ),
      ),
    ),
    builder: (context) => hostSendChooserCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_send_chooser_loading',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sends(const HostSendsState()),
    builder: (context) => hostSendChooserCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_send_chooser_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sends(
      const HostSendsState(
        tasksStatus: HostSendsReadStatus.error,
        setupStatus: HostSendsReadStatus.error,
        quotaStatus: HostSendsReadStatus.error,
        announcement: HostSendsAnnouncement(
          status: HostSendsAnnouncementStatus.unavailable,
        ),
      ),
    ),
    builder: (context) => hostSendChooserCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_sends_empty',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sends(_nothingSent),
    builder: (context) => hostSendsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_sends_loading',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sends(const HostSendsState()),
    builder: (context) => hostSendsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_sends_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sends(
      HostSendsState(
        historyStatus: HostSendsReadStatus.error,
        historyError: _failure,
        tasks: _nothingSent.tasks,
        tasksStatus: HostSendsReadStatus.ready,
      ),
    ),
    builder: (context) => hostSendsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_sends_wide_nothing_picked',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _sends(sendsState),
    builder: (context) => hostSendsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_campaign_no_groups',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _campaign(
      groups: const AsyncData(
        HostSavedAudienceSummaryPage(audiences: [], nextCursor: null),
      ),
    ),
    builder: (context) => _campaignScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_campaign_loading',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _campaign(groups: const AsyncLoading()),
    builder: (context) => _campaignScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_campaign_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _campaign(
      groups: AsyncError(_failure, StackTrace.empty),
    ),
    builder: (context) => _campaignScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_campaign_events_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _campaign(
      groups: AsyncData(
        HostSavedAudienceSummaryPage(
          audiences: [
            HostSavedAudienceSummary(
              organizerId: _organizerId,
              audienceId: 'trivia',
              name: 'Trivia regulars',
              status: 'active',
              isStatic: false,
              revision: 1,
              lastPreviewMatchCount: 61,
              lastPreviewAt: DateTime(2026, 10, 20),
              updatedAt: DateTime(2026, 10, 20),
            ),
          ],
          nextCursor: null,
        ),
      ),
      events: AsyncError(_failure, StackTrace.empty),
    ),
    builder: (context) => _campaignScreen(),
  ),
];
