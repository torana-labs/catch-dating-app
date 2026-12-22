import 'dart:async';

import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_communication_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/sends/campaign_screen.dart';
import 'package:catch_host_app/people/sends/host_organizer_post_controller.dart';
import 'package:catch_host_app/people/sends/sends_body.dart';
import 'package:catch_host_app/people/sends/sends_controller.dart';
import 'package:catch_host_app/people/sends/sends_detail_body.dart';
import 'package:catch_host_app/people/sends/sends_sheets_body.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_host_app/people/widgets/people_scope_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_posts_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Sends: everything the organizer sends to many people at once, and the
/// personal WhatsApp handoffs still to send by hand.
///
/// The history (campaigns, event announcements, follower updates) and the
/// handoff queue sit in the list; Choose what to send, a new campaign or a
/// report open beside it on a wider window and replace it on a phone. It
/// watches [hostSendsControllerProvider] and runs the existing commands:
/// campaigns and handoffs on [hostAudienceControllerProvider], follower
/// updates on [hostOrganizerPostControllerProvider]. An event announcement
/// opens the compose screen.
///
/// Messages opens it on one thing: what to send ([startOnChooser]) or a
/// campaign's report ([initialCampaignId]). It then shows that alone,
/// without the history, and leaving it goes back to Messages.
class HostSendsScreen extends ConsumerStatefulWidget {
  const HostSendsScreen({
    super.key,
    this.initialOrganizerId,
    this.initialSavedAudienceId,
    this.startOnChooser = false,
    this.initialCampaignId,
    this.preferredEventId,
    this.now,
  });

  final String? initialOrganizerId;

  /// Opens a new campaign to this saved audience (`compose=1&audienceId=`).
  final String? initialSavedAudienceId;

  /// Opens on what to send (`compose=choose`), the New message entry.
  final bool startOnChooser;

  /// Opens on this campaign's report (`campaignId=`).
  final String? initialCampaignId;

  /// The event an announcement starts on when it can take one.
  final String? preferredEventId;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostSendsScreen> createState() => _HostSendsScreenState();
}

class _HostSendsScreenState extends ConsumerState<HostSendsScreen> {
  late HostSendsFlow? _flow = widget.initialSavedAudienceId != null
      ? HostSendsCompose(savedAudienceId: widget.initialSavedAudienceId)
      : widget.startOnChooser
      ? const HostSendsChoose()
      : null;

  /// Opened from Messages on one thing, so there is no history behind it.
  bool get _alone => widget.startOnChooser || widget.initialCampaignId != null;
  bool _busy = false;

  /// The last campaign read or command failed.
  bool _campaignFailed = false;
  bool _replanning = false;
  String? _organizerId;
  late final DateTime _openedAt =
      widget.now ?? ref.read(appClockProvider).now();

  @override
  Widget build(BuildContext context) => CatchRoot(
    // The size class is read below the root that measures the window.
    child: Builder(
      builder: (context) {
        final l10n = context.l10n;
        final split =
            !_alone &&
            CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact;
        final scope = ref.watch(
          hostPeopleOrganizerProvider(widget.initialOrganizerId),
        );
        final organizer = scope.organizer;
        if (organizer != null && _organizerId != organizer.id) {
          // Another organizer starts from its history.
          if (_organizerId != null) {
            _flow = widget.startOnChooser ? const HostSendsChoose() : null;
          }
          _organizerId = organizer.id;
          if (widget.initialCampaignId case final campaignId?) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) unawaited(_openCampaign(organizer.id, campaignId));
            });
          }
        }
        final flow = _flow;
        final Widget body;
        if (organizer == null) {
          body = HostPeopleScopeBody(
            organizer: scope,
            onRetry: () => ref
                .read(hostPeopleReadActionsProvider)
                .retryHostPeopleOrganizer(scope.uid),
            onSignIn: () => context.go(Routes.authScreen.path),
          );
        } else {
          final state = ref.watch(
            hostSendsControllerProvider(
              HostSendsRequest(
                organizerId: organizer.id,
                now: _openedAt,
                preferredEventId: widget.preferredEventId,
              ),
            ),
          );
          final list = HostSendsBody(
            state: state,
            busy: _busy,
            replanning: _replanning,
            onChoose: () => setState(() => _flow = const HostSendsChoose()),
            onSettings: () => _openSettings(organizer.id),
            onOpen: (send) => unawaited(_open(organizer, send)),
            onLoadMore: () => ref
                .read(hostSendPagesProvider(organizer.id).notifier)
                .loadMore(),
            onOpenTask: (task) => unawaited(_openTask(task)),
            onReplan: (tasks) => unawaited(_replan(organizer.id, tasks)),
            onLoadMoreTasks: () => ref
                .read(hostManualSendTaskPagesProvider(organizer.id).notifier)
                .loadMore(),
            onRetry: () => ref
                .read(hostSendsReadActionsProvider)
                .retryHostSendsReads(organizer.id),
          );
          final detail = flow == null
              ? CatchPageBody(
                  child: !_alone
                      ? CatchEmptyState(
                          icon: CatchIcons.send,
                          title: l10n.coreCatchFieldVisiblecopySelect,
                        )
                      : _busy || !_campaignFailed
                      ? const CatchLoadingIndicator()
                      : CatchErrorState(
                          title: l10n.hostSendsCampaignType,
                          message: l10n.hostPeopleMessagesErrorBody,
                          retryLabel: l10n.hostPeopleRetry,
                          onRetry: () => unawaited(
                            _openCampaign(
                              organizer.id,
                              widget.initialCampaignId!,
                            ),
                          ),
                        ),
                )
              : CatchPageBody(
                  child: CatchStack(
                    gap: CatchStackGap.g16,
                    children: [
                      // Alone, the first page's title and back are the top
                      // bar's.
                      if (!_alone || !_atEntry(flow))
                        CatchPaneHeader(
                          title: hostSendsFlowTitle(l10n, flow),
                          back: CatchTopBarBack(
                            label: _alone
                                ? l10n.hostPeopleBack
                                : l10n.hostMessagingWorkspaceSends,
                            onPressed: _busy ? null : _closeFlow,
                          ),
                        ),
                      switch (flow) {
                        HostSendsChoose() => HostSendsChooseBody(
                          state: state,
                          onConversation: () => _leave(organizer.id),
                          onCampaign: () =>
                              setState(() => _flow = const HostSendsCompose()),
                          onAnnouncement: () =>
                              unawaited(_announce(organizer, state)),
                          onFollowerUpdate: () => unawaited(
                            _followerUpdate(organizer, state.quota ?? 0),
                          ),
                          onSettings: () => _openSettings(organizer.id),
                          // The list shows the handoffs itself.
                          queue: !_alone || state.activeTasks.isEmpty
                              ? null
                              : HostSendsQueueSection(
                                  state: state,
                                  replanning: _replanning,
                                  onOpenTask: (task) =>
                                      unawaited(_openTask(task)),
                                  onReplan: (tasks) =>
                                      unawaited(_replan(organizer.id, tasks)),
                                  onLoadMore: () => ref
                                      .read(
                                        hostManualSendTaskPagesProvider(
                                          organizer.id,
                                        ).notifier,
                                      )
                                      .loadMore(),
                                  onRetry: () => ref
                                      .read(hostSendsReadActionsProvider)
                                      .retryHostSendsReads(organizer.id),
                                ),
                        ),
                        HostSendsCompose(:final savedAudienceId) =>
                          HostCampaignScreen(
                            key: ValueKey<String?>(
                              '${organizer.id}/$savedAudienceId',
                            ),
                            organizer: organizer,
                            initialSavedAudienceId: savedAudienceId,
                            onBusyChanged: _setBusy,
                          ),
                        HostSendsCampaignReport(:final campaign) =>
                          HostSendsCampaignSection(
                            campaign: campaign,
                            busy: _busy,
                            onApprove: campaign.canApprove
                                ? () => unawaited(
                                    _campaignAction(
                                      (commands) => commands.approveCampaign(
                                        organizerId: organizer.id,
                                        campaign: campaign,
                                      ),
                                    ),
                                  )
                                : null,
                            onSend: campaign.canDispatch
                                ? () => unawaited(
                                    _campaignAction(
                                      (commands) => commands.dispatchCampaign(
                                        organizerId: organizer.id,
                                        campaign: campaign,
                                      ),
                                    ),
                                  )
                                : null,
                            onRefresh: () => unawaited(
                              _openCampaign(organizer.id, campaign.campaignId),
                            ),
                            onNew: () =>
                                setState(() => _flow = const HostSendsChoose()),
                          ),
                        HostSendsSummaryReport(:final send) =>
                          HostSendsReportBody(send: send),
                      },
                    ],
                  ),
                );
          body = split
              ? CatchPaneLayout(
                  pattern: CatchPaneLayoutMode.listDetail,
                  detailOpen: flow != null,
                  children: [
                    CatchPane(child: list),
                    CatchPane(child: detail),
                  ],
                )
              : flow == null && !_alone
              ? list
              : detail;
        }
        const key = ValueKey<String>('host-sends-screen');
        final topBar = CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: widget.startOnChooser
              ? l10n.hostInboxNewMessage
              : widget.initialCampaignId != null
              ? l10n.hostSendsCampaignType
              : l10n.hostMessagingWorkspaceSends,
          back: CatchTopBarBack(
            label: l10n.hostPeopleBack,
            onPressed: _busy ? null : () => _leave(organizer?.id),
          ),
        );
        // Split, the list and the open send are panes that scroll on their
        // own.
        return organizer != null && split
            ? CatchScreen.fixed(key: key, topBar: topBar, body: body)
            : CatchScreen(key: key, topBar: topBar, body: body);
      },
    ),
  );

  /// The page this screen opened on, when it opened on one thing.
  bool _atEntry(HostSendsFlow flow) => widget.startOnChooser
      ? flow is HostSendsChoose
      : flow is HostSendsCampaignReport;

  void _closeFlow() {
    if (_busy) return;
    if (widget.initialCampaignId != null) {
      _leave(_organizerId);
      return;
    }
    setState(
      () => _flow = widget.startOnChooser ? const HostSendsChoose() : null,
    );
  }

  /// Something went out: the history shows it, or Messages does.
  void _sent() {
    if (_alone) {
      _leave(_organizerId);
    } else {
      setState(() => _flow = null);
    }
  }

  /// Back to Messages: the page under this one when Messages opened it.
  void _leave(String? organizerId) {
    if (_alone && context.canPop()) {
      context.pop();
      return;
    }
    context.goNamed(
      Routes.hostInboxScreen.name,
      queryParameters: {'organizerId': ?organizerId},
    );
  }

  void _setBusy(bool value) {
    if (!mounted || _busy == value) return;
    setState(() => _busy = value);
  }

  void _openSettings(String organizerId) => context.pushNamed(
    Routes.hostOrganizerMessagingScreen.name,
    pathParameters: {'organizerId': organizerId},
  );

  Future<void> _open(Organizer organizer, HostSendSummary send) async {
    switch (send) {
      case HostCampaignSendSummary(:final campaignId):
        await _openCampaign(organizer.id, campaignId);
      case HostAnnouncementSendSummary() || HostFollowerUpdateSendSummary():
        setState(() => _flow = HostSendsSummaryReport(send));
    }
  }

  Future<void> _openCampaign(String organizerId, String campaignId) =>
      _campaignAction(
        (commands) => commands.getCampaignReport(
          organizerId: organizerId,
          campaignId: campaignId,
        ),
      );

  Future<void> _campaignAction(
    Future<HostCampaign> Function(HostAudienceController commands) action,
  ) async {
    if (_busy) return;
    final organizerId = _organizerId;
    _campaignFailed = false;
    _setBusy(true);
    try {
      // provider-graph: ownership-widget-async-callback:_HostSendsScreenState._campaignAction:await:action watch CAT156 -- Carried from the Sends workspace: each action is a hostAudienceControllerProvider campaign command; this method holds only the local busy flag and the campaign the report shows.
      final campaign = await action(ref.read(hostAudienceControllerProvider));
      if (mounted && organizerId == _organizerId) {
        setState(() => _flow = HostSendsCampaignReport(campaign));
      }
    } on Object catch (error) {
      _campaignFailed = true;
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.organizer,
        );
      }
    } finally {
      _setBusy(false);
    }
  }

  /// Opens the compose screen on the announcement's event; it confirms the
  /// send itself.
  Future<void> _announce(Organizer organizer, HostSendsState state) async {
    final event = state.announcement.event;
    if (event == null) return;
    final sent = await context.pushNamed<Object?>(
      Routes.hostNewMessageScreen.name,
      queryParameters: {'organizerId': organizer.id, 'eventId': event.id},
    );
    if (mounted && sent != null) _sent();
  }

  Future<void> _followerUpdate(Organizer organizer, int remainingQuota) async {
    if (_busy || remainingQuota <= 0) return;
    final organizerId = organizer.id;
    final whatsappAvailable = await _followerWhatsappAvailable(organizerId);
    if (!mounted || organizerId != _organizerId) return;
    final posted = await showHostFollowerUpdateSheet(
      context: context,
      remainingQuota: remainingQuota,
      weeklyQuota: OrganizerPostsRepository.weeklyQuota,
      requestIdFactory: HostOrganizerPostController.generateRequestId,
      whatsappAvailable: whatsappAvailable,
      onSubmitPost: ({required requestId, required text, required whatsapp}) =>
          // provider-graph: ownership-widget-async:_HostSendsScreenState._followerUpdate:await:hostOrganizerPostControllerProvider.createPost watch CAT156 -- Carried from the Sends workspace: the post controller owns the callable; the sheet holds the pending flag and the request id, and this callback only names the organizer.
          ref
              .read(hostOrganizerPostControllerProvider)
              .createPost(
                organizerId: organizerId,
                requestId: requestId,
                text: text,
                whatsapp: whatsapp,
              )
              .then((response) => response.whatsapp?.queuedCount),
    );
    if (!mounted || !posted) return;
    _sent();
  }

  /// The WhatsApp switch needs an active number holding an approved
  /// organizer_follower_update template with one body variable; the server
  /// re-checks both. A setup read that fails leaves the switch off.
  Future<bool> _followerWhatsappAvailable(String organizerId) async {
    try {
      final setup = await ref.read(
        hostMessagingSetupProvider(organizerId).future,
      );
      return setup.connection?.isActive == true &&
          setup.templates.any(
            (template) =>
                template.name == 'organizer_follower_update' &&
                template.isApproved &&
                !template.hasMediaHeader &&
                template.variableNames.length == 1,
          );
    } on Object {
      return false;
    }
  }

  Future<void> _openTask(HostManualSendTask task) async {
    await showCatchBottomSheet<bool>(
      context: context,
      builder: (_) => HostManualSendSheet(
        task: task,
        onOpenWhatsapp: _openWhatsapp,
        onMark: (task, action) => ref
            .read(hostAudienceControllerProvider)
            .markManualSendTask(task, action),
      ),
    );
  }

  /// Checks the stored number again, opens WhatsApp with the prepared
  /// message and records that it opened.
  Future<HostManualSendTask> _openWhatsapp(
    HostManualSendTask task, {
    required bool Function() stillOpen,
  }) => openHostManualSendHandoff(
    commands: ref.read(hostAudienceControllerProvider),
    links: ref.read(externalLinkControllerProvider),
    task: task,
    stillOpen: stillOpen,
    openFailedMessage: context.l10n.hostCustomersWhatsappOpenFailed,
  );

  Future<void> _replan(
    String organizerId,
    List<HostManualSendTask> tasks,
  ) async {
    if (_replanning) return;
    setState(() => _replanning = true);
    try {
      // provider-graph: ownership-widget-async:_HostSendsScreenState._replan:await:hostAudienceControllerProvider.replanManualSendTasks watch CAT156 -- Carried from the manual send list: the audience controller checks the routes; this method holds only the local flag and shows the results sheet.
      final result = await ref
          .read(hostAudienceControllerProvider)
          .replanManualSendTasks(
            organizerId: organizerId,
            taskIds: tasks.map((task) => task.taskId).take(50).toList(),
          );
      if (!mounted) return;
      await showCatchBottomSheet<void>(
        context: context,
        builder: (_) => HostManualSendReplanSheet(
          tasks: tasks,
          results: {for (final item in result.results) item.taskId: item},
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.organizer,
        );
      }
    } finally {
      if (mounted) setState(() => _replanning = false);
    }
  }
}

/// The detail pane's title.
String hostSendsFlowTitle(AppLocalizations l10n, HostSendsFlow flow) =>
    switch (flow) {
      HostSendsChoose() => l10n.hostSendsChooseIntent,
      HostSendsCompose() => l10n.hostsHostAudienceCampaign,
      HostSendsCampaignReport() => l10n.hostSendsCampaignType,
      HostSendsSummaryReport(:final send) => switch (send) {
        HostFollowerUpdateSendSummary() => l10n.hostSendsFollowerUpdateChannel,
        _ => l10n.hostSendsAnnouncementType,
      },
    };

/// Checks [task]'s stored number again, opens WhatsApp with the prepared
/// message and records that it opened. The callers pass [commands] and
/// [links] read before any await, so a handoff that opens after its sheet
/// or screen closed is still recorded. If the sheet closed while the number
/// was checked ([stillOpen] false), nothing opens and the checked task comes
/// back unchanged.
Future<HostManualSendTask> openHostManualSendHandoff({
  required HostAudienceController commands,
  required ExternalLinkController links,
  required HostManualSendTask task,
  required bool Function() stillOpen,
  required String openFailedMessage,
}) async {
  final validated = await commands.validateManualSendTaskLaunch(task);
  if (!stillOpen()) return validated;
  final opened = await links.openWhatsappHandoff(
    phoneE164: validated.phoneE164,
    message: validated.prefillText,
  );
  if (!opened) throw ExternalActionException(openFailedMessage);
  return commands.recordManualHandoffOpened(validated);
}
