import 'dart:async';

import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_communication_repository.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/sends/campaign_screen.dart';
import 'package:catch_host_app/people/sends/host_organizer_post_controller.dart';
import 'package:catch_host_app/people/sends/manual_send_handoff.dart';
import 'package:catch_host_app/people/sends/new_message_body.dart';
import 'package:catch_host_app/people/sends/sends_body.dart';
import 'package:catch_host_app/people/sends/sends_controller.dart';
import 'package:catch_host_app/people/sends/sends_detail_body.dart';
import 'package:catch_host_app/people/sends/sends_sheets_body.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_host_app/people/widgets/people_scope_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_posts_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/drafts/form_draft_controller.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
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

  /// A new campaign's form is sending something.
  bool _composing = false;

  /// The campaign whose report is being read, and what runs on the open one.
  String? _opening;
  int _request = 0;
  HostCampaignAction? _running;

  /// The campaign the last read or command was about, and why it failed.
  ({String campaignId, Object error})? _failed;
  bool _replanning = false;

  /// Why the handoffs' other routes could not be checked.
  Object? _replanError;
  String? _organizerId;
  late final DateTime _openedAt =
      widget.now ?? ref.read(appClockProvider).now();

  /// Leaving while it sends would hide whether it went out.
  bool get _busy => _composing || _running != null;

  /// A page opened from this screen's own, which back closes first. A report
  /// opened from Messages has nothing under it, whatever it leads to.
  bool get _inner => switch (_flow) {
    final flow? => widget.initialCampaignId == null && !_atEntry(flow),
    null => false,
  };

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && !_inner,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _closeFlow();
    },
    child: CatchRoot(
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
              onSignIn: () => hostSwitchTo(context, Routes.authScreen),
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
              opening: _opening,
              // An open report says over its own buttons what failed.
              failed: flow is HostSendsCampaignReport ? null : _failed,
              replanning: _replanning,
              replanError: _replanError,
              onChoose: _choose,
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
            // Beside the list the open send has its own header; alone on the
            // screen it has the top bar.
            final header = split && flow != null
                ? CatchPaneHeader(
                    title: hostSendsFlowTitle(l10n, flow),
                    back: CatchTopBarBack(
                      label: l10n.hostMessagingWorkspaceSends,
                      onPressed: _closeFlow,
                    ),
                  )
                : null;
            final detail = switch (flow) {
              // The list says why there is nothing to pick.
              null when !_alone && (state.history?.items.isEmpty ?? true) =>
                const SizedBox.shrink(),
              null when !_alone => CatchEmptyState(
                icon: CatchIcons.conversations,
                title: l10n.hostSendsNoneSelected,
              ),
              // The one campaign this screen was opened on.
              null => CatchDataBody<HostCampaign>(
                data: _failed == null
                    ? const CatchData.loading()
                    : CatchData.failed(
                        CatchErrorState(
                          title: l10n.hostSendsCampaignErrorTitle,
                          message: l10n.hostPeopleMessagesErrorBody,
                          retryLabel: l10n.hostPeopleRetry,
                          onRetry: () => unawaited(
                            _openCampaign(
                              organizer.id,
                              widget.initialCampaignId!,
                            ),
                          ),
                        ),
                      ),
                sample: _campaignSample,
                sectionsBuilder: (campaign) => [
                  HostSendsCampaignSection(
                    campaign: campaign,
                    onAction: (_) {},
                  ),
                ],
              ),
              HostSendsChoose() => HostNewMessageBody(
                header: header,
                state: state,
                onConversation: () => hostWorkspaceDone(context),
                onGroup: () => setState(() => _flow = const HostSendsCompose()),
                onEvent: () => unawaited(_announce(organizer, state)),
                onFollowers: () =>
                    unawaited(_followerUpdate(organizer, state.quota ?? 0)),
                onSetUpWhatsapp: () => _openSettings(organizer.id),
                // The list shows the handoffs itself.
                queue: !_alone || state.activeTasks.isEmpty
                    ? null
                    : HostSendsQueueSection(
                        state: state,
                        explained: false,
                        replanning: _replanning,
                        error: _replanError,
                        onOpenTask: (task) => unawaited(_openTask(task)),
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
              HostSendsCompose(:final savedAudienceId) => HostCampaignScreen(
                key: ValueKey<String?>('${organizer.id}/$savedAudienceId'),
                header: header,
                organizer: organizer,
                initialSavedAudienceId: savedAudienceId,
                onBusyChanged: (composing) {
                  if (mounted) setState(() => _composing = composing);
                },
              ),
              HostSendsCampaignReport(:final campaign) =>
                CatchPageBody.sections([
                  ?header,
                  HostSendsCampaignSection(
                    campaign: campaign,
                    running: _running,
                    error: _failed?.campaignId == campaign.campaignId
                        ? _failed?.error
                        : null,
                    onAction: (action) =>
                        unawaited(_act(action, organizer.id, campaign)),
                  ),
                ]),
              HostSendsSummaryReport(:final send) => CatchPageBody.sections([
                ?header,
                HostSendsReportBody(send: send),
              ]),
            };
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
            title: !split && flow != null && !(_alone && _atEntry(flow))
                ? hostSendsFlowTitle(l10n, flow)
                : widget.startOnChooser
                ? l10n.hostInboxNewMessage
                : widget.initialCampaignId != null
                ? l10n.hostSendsCampaignType
                : l10n.hostMessagingWorkspaceSends,
            back: CatchTopBarBack(
              label: l10n.hostPeopleBack,
              onPressed: !split && _inner ? _closeFlow : null,
            ),
            action: organizer == null || _alone || (!split && flow != null)
                ? null
                : CatchTopBarAction(
                    key: const ValueKey<String>('host-sends-new-message'),
                    label: l10n.hostSendsChooseIntent,
                    onPressed: _choose,
                  ),
          );
          // Split, the list and the open send are panes that scroll on their
          // own.
          return organizer != null && split
              ? CatchScreen.fixed(key: key, topBar: topBar, body: body)
              : CatchScreen(key: key, topBar: topBar, body: body);
        },
      ),
    ),
  );

  /// The page this screen opened on, when it opened on one thing.
  bool _atEntry(HostSendsFlow flow) => switch (flow) {
    HostSendsChoose() => widget.startOnChooser,
    HostSendsCampaignReport() => widget.initialCampaignId != null,
    HostSendsCompose(:final savedAudienceId) =>
      savedAudienceId != null &&
          savedAudienceId == widget.initialSavedAudienceId,
    HostSendsSummaryReport() => false,
  };

  /// Something else was opened, so a report still being read no longer is.
  void _forgetOpening() {
    _opening = null;
    _request++;
  }

  void _choose() {
    if (_busy) return;
    setState(() {
      _forgetOpening();
      _flow = const HostSendsChoose();
    });
  }

  void _closeFlow() {
    if (_busy) return;
    setState(() {
      _forgetOpening();
      _flow = widget.startOnChooser ? const HostSendsChoose() : null;
      _failed = null;
    });
  }

  /// Something went out: the history shows it, or Messages does.
  void _sent() {
    if (_alone) {
      hostWorkspaceDone(context);
    } else {
      setState(() => _flow = null);
    }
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
        setState(() {
          _forgetOpening();
          _flow = HostSendsSummaryReport(send);
        });
    }
  }

  Future<void> _openCampaign(
    String organizerId,
    String campaignId, {
    HostCampaignAction? action,
  }) => _campaignCommand(
    campaignId,
    action,
    (commands) => commands.getCampaignReport(
      organizerId: organizerId,
      campaignId: campaignId,
    ),
  );

  Future<void> _act(
    HostCampaignAction action,
    String organizerId,
    HostCampaign campaign,
  ) async {
    switch (action) {
      case HostCampaignAction.approve:
        await _campaignCommand(
          campaign.campaignId,
          action,
          (commands) => commands.approveCampaign(
            organizerId: organizerId,
            campaign: campaign,
          ),
        );
      case HostCampaignAction.send:
        await _campaignCommand(
          campaign.campaignId,
          action,
          (commands) => commands.dispatchCampaign(
            organizerId: organizerId,
            campaign: campaign,
          ),
        );
      case HostCampaignAction.refresh:
        await _openCampaign(organizerId, campaign.campaignId, action: action);
      case HostCampaignAction.newCampaign:
        _choose();
      case HostCampaignAction.cancel:
        break; // Only a campaign being written offers it.
    }
  }

  /// Reads a campaign's report, or runs [action] on the open one, and shows
  /// what comes back. Why it failed stays at its row, or over its buttons.
  Future<void> _campaignCommand(
    String campaignId,
    HostCampaignAction? action,
    Future<HostCampaign> Function(HostAudienceController commands) command,
  ) async {
    if (_busy) return;
    final request = ++_request;
    final organizerId = _organizerId;
    setState(() {
      _opening = action == null ? campaignId : null;
      _running = action;
      _failed = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostSendsScreenState._campaignCommand:await:command watch CAT156 -- Carried from the Sends workspace: each command is a hostAudienceControllerProvider campaign command; this method holds only what runs, why it failed and the campaign the report shows.
      final campaign = await command(ref.read(hostAudienceControllerProvider));
      if (mounted && request == _request && organizerId == _organizerId) {
        setState(() => _flow = HostSendsCampaignReport(campaign));
      }
    } on Object catch (error) {
      if (mounted && request == _request) {
        setState(
          () => _failed = (campaignId: campaignId, error: writeFailure(error)),
        );
      }
    } finally {
      if (mounted && request == _request) {
        setState(() {
          _opening = null;
          _running = null;
        });
      }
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
    // Open as long as the sheet is, so closing it keeps what was typed.
    final form = formDraftControllerProvider('follower-post/$organizerId');
    final kept = ref.listenManual(form, (_, _) {});
    final draft = ref.read(form.notifier);
    final typed = (await ref.read(form.future))?['text'];
    if (!mounted) return kept.close();
    // A teammate may have posted since this page opened.
    ref.read(hostSendsReadActionsProvider).recountFollowerUpdates(organizerId);
    final posted = await showHostFollowerUpdateSheet(
      context: context,
      remainingQuota: remainingQuota,
      weeklyQuota: OrganizerPostsRepository.weeklyQuota,
      watchAllowance: (sheet) => Consumer(
        builder: (_, ref, _) {
          final read = catchAsyncStateFromAsyncValue(
            ref.watch(followerUpdateAllowanceProvider(organizerId)),
          );
          return sheet(
            read.value?.whatsapp,
            read.hasData
                ? HostSendsReadStatus.ready
                : read.hasError
                ? HostSendsReadStatus.error
                : HostSendsReadStatus.loading,
          );
        },
      ),
      requestIdFactory: HostOrganizerPostController.generateRequestId,
      text: typed is String ? typed : '',
      onText: (text) => draft.keep(text.trim().isEmpty ? null : {'text': text}),
      onSubmitPost: ({required requestId, required text}) =>
          // The post controller owns the send; the sheet holds the pending flag
          // and the request id.
          ref
              .read(hostOrganizerPostControllerProvider)
              .createPost(
                organizerId: organizerId,
                requestId: requestId,
                text: text,
              )
              .then((response) => response.whatsapp?.queuedCount),
    );
    if (posted) await draft.drop();
    kept.close();
    if (!mounted || !posted) return;
    ref.read(hostSendsReadActionsProvider).recountFollowerUpdates(organizerId);
    _sent();
  }

  Future<void> _openTask(HostManualSendTask task) => showHostManualSendSheet(
    context,
    commands: ref.read(hostAudienceControllerProvider),
    links: ref.read(externalLinkControllerProvider),
    task: task,
  );

  Future<void> _replan(
    String organizerId,
    List<HostManualSendTask> tasks,
  ) async {
    if (_replanning) return;
    setState(() {
      _replanning = true;
      _replanError = null;
    });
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
      if (mounted) setState(() => _replanError = error);
    } finally {
      if (mounted) setState(() => _replanning = false);
    }
  }
}

/// What a campaign's report loads as; nobody ever reads it.
const _campaignSample = HostCampaign(
  organizerId: 'sample',
  campaignId: 'sample',
  status: 'completed',
  revision: 0,
  audienceCounts: HostCampaignCounts({'total': 20, 'reachable': 20}),
  deliveryCounts: HostCampaignCounts({}),
  senderStatus: '',
  templateStatus: '',
  canApprove: false,
  canDispatch: false,
  blockers: {},
);

/// The open send's title.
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
