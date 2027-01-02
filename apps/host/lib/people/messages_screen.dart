import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_host_app/people/conversation/conversation_body.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_drafts.dart';
import 'package:catch_host_app/people/conversation/conversation_pages_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_screen.dart';
import 'package:catch_host_app/people/group_thread_screen.dart';
import 'package:catch_host_app/people/host_audience_view.dart';
import 'package:catch_host_app/people/messages_body.dart';
import 'package:catch_host_app/people/messages_controller.dart';
import 'package:catch_host_app/people/messages_filter_sheet.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The inbox route's Messages: a conversation link, or a program's
/// conversations.
///
/// On a phone an open conversation (`threadId`) takes the whole screen and
/// back returns to the People tab's Messages view. Otherwise it draws the
/// People screen on its Messages view ([HostMessagesInboxBody]), with the
/// conversation beside the list on a wider window. A plain inbox link
/// redirects to the People route's Messages view instead.
class HostMessagesScreen extends ConsumerStatefulWidget {
  const HostMessagesScreen({
    super.key,
    this.initialOrganizerId,
    this.threadId,
    this.threadScope,
    this.initialScope,
    this.initialSegment = HostInboxAudienceSegment.booked,
    this.now,
  });

  final String? initialOrganizerId;

  /// The open conversation: a person (`uid:`, `contact:`) or one of their
  /// sources (a Catch conversation id or a WhatsApp thread id).
  final String? threadId;

  /// The scope the open conversation is read in; null reads it from the
  /// conversation itself.
  final HostInboxScope? threadScope;

  /// The scope the list opens on; null lists every conversation.
  final HostInboxScope? initialScope;
  final HostInboxAudienceSegment initialSegment;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostMessagesScreen> createState() => _HostMessagesScreenState();
}

class _HostMessagesScreenState extends ConsumerState<HostMessagesScreen> {
  /// Reply drafts for the conversation open on a phone.
  final _drafts = HostReplyDrafts();

  @override
  void dispose() {
    _drafts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CatchRoot(
    // The size class is read below the root that measures the window.
    child: Builder(
      builder: (context) {
        final threadId = widget.threadId?.trim();
        final organizer = ref
            .watch(hostPeopleOrganizerProvider(widget.initialOrganizerId))
            .organizer;
        if (!HostMessagesInboxBody.splitOf(context) &&
            organizer != null &&
            threadId != null &&
            threadId.isNotEmpty) {
          if (isHostGroupThread(threadId)) {
            return HostGroupThreadScreen(
              organizerId: organizer.id,
              threadId: threadId,
              onBack: () => hostWorkspaceBack(context),
            );
          }
          final conversation = HostConversationRequest(
            organizerId: organizer.id,
            selection: threadId,
            scope: widget.threadScope,
          );
          return HostConversationScreen(
            key: ValueKey<HostConversationRequest>(conversation),
            request: conversation,
            drafts: _drafts,
            onBack: () => hostWorkspaceBack(context),
          );
        }
        return HostPeopleScreen(
          initialOrganizerId: widget.initialOrganizerId,
          view: HostAudienceView.messages,
          threadId: threadId,
          threadScope: widget.threadScope,
          messagesScope: widget.initialScope,
          messagesSegment: widget.initialSegment,
          now: widget.now,
        );
      },
    ),
  );
}

/// The People tab's Messages view: every conversation with the organizer,
/// Catch and WhatsApp together, newest first, narrowed by a name search and
/// the filter sheet: what to show, and one event (with its Booked and
/// Prospective people), program or General inquiries.
///
/// It keeps the filters, segment and search, watches
/// [hostMessagesControllerProvider] and opens a conversation. On a wider
/// window the open conversation sits beside the list, kept in the People
/// route as `threadId` with its scope; on a phone a conversation opens on
/// the inbox route ([HostMessagesScreen]).
class HostMessagesInboxBody extends ConsumerStatefulWidget {
  const HostMessagesInboxBody({
    super.key,
    required this.organizerId,
    this.threadId,
    this.threadScope,
    this.initialScope,
    this.initialSegment = HostInboxAudienceSegment.booked,
    this.now,
  });

  final String organizerId;

  /// The conversation open beside the list on a wider window.
  final String? threadId;

  /// The scope the open conversation is read in; null reads it from the
  /// conversation itself.
  final HostInboxScope? threadScope;

  /// The scope the list opens on; null lists every conversation.
  final HostInboxScope? initialScope;
  final HostInboxAudienceSegment initialSegment;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  /// Whether this window shows a conversation beside the list.
  static bool splitOf(BuildContext context) =>
      CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact;

  @override
  ConsumerState<HostMessagesInboxBody> createState() =>
      _HostMessagesInboxBodyState();
}

class _HostMessagesInboxBodyState extends ConsumerState<HostMessagesInboxBody> {
  HostMessagesFilter _filter = HostMessagesFilter.all;
  late HostInboxScope? _scope = widget.initialScope;
  late HostInboxAudienceSegment _segment = widget.initialSegment;
  String _query = '';

  /// Reply drafts for every conversation opened here, by person, scope and
  /// route; cleared when the account changes.
  final _drafts = HostReplyDrafts();
  String? _accountId;

  @override
  void dispose() {
    _drafts.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HostMessagesInboxBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final scope = widget.initialScope;
    if (scope != null && scope != oldWidget.initialScope) {
      _scope = scope;
      _segment = widget.initialSegment;
    }
  }

  @override
  Widget build(BuildContext context) {
    final split = HostMessagesInboxBody.splitOf(context);
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    if (!uid.isLoading) {
      if (_accountId != null && _accountId != uid.value) {
        // Cleared after this frame: the open conversation listens.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _drafts.clear();
        });
      }
      _accountId = uid.value;
    }
    final l10n = context.l10n;
    final organizerId = widget.organizerId;
    final now = widget.now ?? ref.read(appClockProvider).now();
    final threadId = widget.threadId?.trim();
    final group = split && isHostGroupThread(threadId);
    final conversation = !split || group || threadId == null || threadId.isEmpty
        ? null
        : HostConversationRequest(
            organizerId: organizerId,
            selection: threadId,
            scope: widget.threadScope,
          );
    final state = ref.watch(hostMessagesControllerProvider(_request(now)));
    final list = HostMessagesBody(
      state: state,
      now: now,
      selectedThreadId: conversation == null && !group ? null : threadId,
      onFilters: () => unawaited(_openFilters(now)),
      onClearFilters: () => setState(() {
        _filter = HostMessagesFilter.all;
        _scope = null;
        _segment = HostInboxAudienceSegment.booked;
      }),
      onSegment: (segment) => setState(() => _segment = segment),
      onSearch: (query) => setState(() => _query = query),
      onMore: () => _loadMore(state),
      onOpenGroup: (group) => _openThread(split: split, threadId: group.id),
      onOpenThread: (thread) => _openThread(
        split: split,
        threadId: thread.personId,
        scope: switch (_scope) {
          final scope? when !scope.isProgram => scope,
          _ => switch (thread.eventId) {
            final eventId? => HostInboxScope.event(eventId),
            null => const HostInboxScope.general(),
          },
        },
      ),
      onRetry: () {
        ref
            .read(hostMessagesReadActionsProvider)
            .retryHostMessagesReads(organizerId);
        if (_scope?.programId case final programId?) {
          ref.invalidate(organizerProgramViewStreamProvider(programId));
        }
      },
    );
    if (!split) return list;
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      detailOpen: conversation != null || group,
      children: [
        CatchPane(child: list),
        if (group)
          HostGroupThreadPane(
            key: ValueKey<String>(threadId!),
            organizerId: organizerId,
            threadId: threadId,
            onBack: _closeThread,
          )
        else if (conversation != null)
          HostConversationScreen(
            key: ValueKey<HostConversationRequest>(conversation),
            request: conversation,
            drafts: _drafts,
            presentation: HostConversationPresentation.pane,
            onBack: () => _closeThread(),
          )
        else if (state.threads.isEmpty && state.groups.isEmpty)
          // The list says why there is nothing to pick.
          const SizedBox.shrink()
        else
          CatchPane(
            child: CatchEmptyState(
              icon: CatchIcons.chat,
              title: l10n.hostInboxSelectConversationTitle,
            ),
          ),
      ],
    );
  }

  HostMessagesRequest _request(DateTime now) => HostMessagesRequest(
    organizerId: widget.organizerId,
    day: DateTime(now.year, now.month, now.day),
    filter: _filter,
    scope: _scope,
    segment: _segment,
    query: _query,
  );

  /// The sheet reads the same list, so a tapped choice shows at once in it
  /// and behind it.
  Future<void> _openFilters(DateTime now) => showCatchBottomSheet<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (sheetContext, setSheetState) {
        void apply(VoidCallback change) {
          if (!mounted) return;
          setState(change);
          setSheetState(() {});
        }

        return Consumer(
          builder: (_, sheetRef, _) => HostMessagesFilterSheet(
            state: sheetRef.watch(
              hostMessagesControllerProvider(_request(now)),
            ),
            onFilter: (filter) => apply(() => _filter = filter),
            onScope: (scope) => apply(() {
              if (scope == _scope) return;
              _scope = scope;
              _segment = HostInboxAudienceSegment.booked;
            }),
            onDone: () => Navigator.of(sheetContext).pop(),
          ),
        );
      },
    ),
  );

  void _openThread({
    required bool split,
    required String threadId,
    HostInboxScope? scope,
  }) => openHostConversation(
    context,
    organizerId: widget.organizerId,
    threadId: threadId,
    beside: split,
    scope: scope,
  );

  /// Beside the list, an open conversation is part of its address.
  void _closeThread() => hostSwitchTo(
    context,
    Routes.hostAudienceScreen,
    query: {'organizerId': widget.organizerId, 'view': 'messages'},
  );

  /// Every source with older conversations reads its next page, as the list
  /// shows them together by time.
  void _loadMore(HostMessagesState state) {
    bool ready(HostMessagesMore more) =>
        more == HostMessagesMore.more || more == HostMessagesMore.failed;
    final organizerId = widget.organizerId;
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider)).value;
    if (uid != null && ready(state.moreCatch)) {
      unawaited(ref.read(hostInboxCatchPagesProvider(uid).notifier).loadMore());
    }
    if (ready(state.moreWhatsapp)) {
      ref
          .read(hostWhatsappThreadPagesProvider(organizerId).notifier)
          .loadMore();
    }
    if (ready(state.moreSends)) {
      ref.read(hostSendPagesProvider(organizerId).notifier).loadMore();
    }
  }
}

/// Opens a conversation: [beside] its list in the People tab on a wider window;
/// on a phone over the page it was asked from, on the inbox route.
void openHostConversation(
  BuildContext context, {
  required String organizerId,
  required String threadId,
  required bool beside,
  HostInboxScope? scope,
}) {
  final query = {
    'organizerId': organizerId,
    if (beside) 'view': 'messages',
    'threadId': threadId,
    if (scope != null) ...hostConversationScopeQuery(scope),
  };
  if (beside) {
    hostSwitchTo(context, Routes.hostAudienceScreen, query: query);
  } else {
    unawaited(
      context.pushNamed(Routes.hostInboxScreen.name, queryParameters: query),
    );
  }
}

/// A conversation scope as route query: `eventId`, `programId` or
/// `scope=general`.
Map<String, String> hostConversationScopeQuery(HostInboxScope scope) =>
    switch (scope.kind) {
      HostInboxScopeKind.event => {'eventId': scope.eventId!},
      HostInboxScopeKind.program => {'programId': scope.programId!},
      HostInboxScopeKind.general => const {'scope': 'general'},
    };
