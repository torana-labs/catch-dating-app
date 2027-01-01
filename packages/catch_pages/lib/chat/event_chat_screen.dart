import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_messaging/domain/event_chat_timing.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/chat/widgets/chat_loading_body.dart';
import 'package:catch_pages/chat/widgets/event_chat_page_body.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// An event's group chat: the room's messages, its schedule in the top bar
/// and, by role, the moves a member or a host can make. [embedded] draws it
/// as the detail pane of the split Chats list, under a pane header.
class EventChatScreen extends ConsumerStatefulWidget {
  const EventChatScreen({
    super.key,
    required this.eventId,
    this.pickSchedule,
    this.embedded = false,
  });
  final String eventId;
  final bool embedded;
  final Future<({DateTime opensAt, DateTime closesAt})?> Function(BuildContext)?
  pickSchedule;
  @override
  ConsumerState<EventChatScreen> createState() => _EventChatScreenState();
}

class _EventChatScreenState extends ConsumerState<EventChatScreen>
    with WidgetsBindingObserver {
  /// The times picked for the chat could not be used. It stays over the
  /// composer until something else is done to the chat.
  bool _scheduleRefused = false;
  final _draft = TextEditingController();
  final _scroll = CatchMessageListController();
  String? _replyId, _reactionId;
  bool _announcement = false;
  bool _resumed = true;
  bool _ownedDialog = false;
  bool _dialogBackgrounded = false;
  bool? _active;
  Timer? _clock;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resumed =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _draft.addListener(_draftChanged);
  }

  EventChatController get _controller =>
      ref.read(eventChatControllerProvider(widget.eventId).notifier);
  void _draftChanged() =>
      _controller.draftChanged(_draft.text.trim().isNotEmpty);
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (!_resumed && _ownedDialog) {
      _dialogBackgrounded = true;
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _syncActive(bool active) {
    if (_active == active) {
      return;
    }
    _active = active;
    _clock?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _active != active) {
        return;
      }
      _controller.setForeground(active);
      if (active) {
        _clock = Timer.periodic(EventChatTiming.presenceDisplayTick, (_) {
          if (mounted) {
            setState(() {});
          }
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _draft.removeListener(_draftChanged);
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String reviewedUid) async {
    final uid = ref.read(uidProvider).asData?.value;
    if (uid != reviewedUid || !_begins()) {
      return;
    }
    final text = _draft.text.trim();
    final reply = _replyId;
    final reviewed = ref
        .read(eventChatControllerProvider(widget.eventId))
        .asData
        ?.value;
    final announcement = _announcement;
    final sent = await _controller.send(
      text,
      reviewedUid: reviewedUid,
      replyToMessageId: reply,
      announcement:
          announcement || reviewed?.access.roomStatus == 'announcementsOnly',
    );
    if (!mounted || ref.read(uidProvider).asData?.value != uid || !sent) {
      return;
    }
    // What was sent leaves the box, or Send would post it again; what was
    // written or chosen since stays.
    final now = _draft.text.trim();
    if (now == text) {
      _draft.clear();
    } else if (now.startsWith('$text ') || now.startsWith('$text\n')) {
      _draft.text = now.substring(text.length).trimLeft();
    }
    setState(() {
      if (_replyId == reply) _replyId = null;
      // An announcement notifies everyone, so it is chosen for one message.
      if (announcement) _announcement = false;
    });
    unawaited(_scroll.showNewest());
  }

  /// One change at a time: a second would be dropped after the person had
  /// answered its questions, so it does not start. One that starts takes down
  /// what was said about the last schedule.
  bool _begins() {
    final chat = ref.read(eventChatControllerProvider(widget.eventId));
    if (chat.asData?.value.busy ?? true) return false;
    if (_scheduleRefused) setState(() => _scheduleRefused = false);
    return true;
  }

  /// What the person answers in the sheet or dialog that [open] shows over the
  /// chat, which stays read under it. Null after the app was left meanwhile.
  Future<T?> _ask<T>(Future<T?> Function() open) async {
    _ownedDialog = true;
    _dialogBackgrounded = false;
    try {
      final answer = await open();
      return _dialogBackgrounded ? null : answer;
    } finally {
      _ownedDialog = false;
      if (mounted) {
        _syncActive(_resumed && (ModalRoute.isCurrentOf(context) ?? true));
      }
    }
  }

  Future<void> _handleAccessAction(
    EventChatAction action,
    String reviewedUid,
  ) async {
    if (!_begins()) return;
    if (action != EventChatAction.schedule &&
        action != EventChatAction.archive) {
      await _controller.updateAccess(action, reviewedUid: reviewedUid);
      return;
    }
    final provider = eventChatControllerProvider(widget.eventId);
    final reviewed = ref.read(provider).asData?.value;
    if (reviewed == null ||
        reviewed.uid != reviewedUid ||
        !reviewed.access.canManage) {
      return;
    }
    _ownedDialog = true;
    _dialogBackgrounded = false;
    try {
      ({DateTime opensAt, DateTime closesAt})? window;
      if (action == EventChatAction.schedule) {
        window = await (widget.pickSchedule ?? _pickSchedule)(context);
        if (!mounted || window == null) {
          return;
        }
        if (!window.opensAt.isAfter(DateTime.now()) ||
            !window.closesAt.isAfter(window.opensAt)) {
          setState(() => _scheduleRefused = true);
          return;
        }
      } else {
        final confirmed = await showCatchConfirmDialog(
          context: context,
          copy: catchDialogCopy(context.l10n),
          title: context.l10n.eventChatArchive,
          message: context.l10n.eventChatArchiveDisclosure,
          confirmLabel: context.l10n.eventChatArchive,
          danger: true,
        );
        if (confirmed != true || !mounted) {
          return;
        }
      }
      final latest = ref.read(provider).asData?.value;
      if (_dialogBackgrounded ||
          !_resumed ||
          ref.read(uidProvider).asData?.value != reviewedUid ||
          latest == null ||
          latest.uid != reviewedUid ||
          latest.busy ||
          latest.access.roomRevision != reviewed.access.roomRevision) {
        return;
      }
      await _controller.updateAccess(
        action,
        reviewedUid: reviewedUid,
        opensAt: window?.opensAt,
        closesAt: window?.closesAt,
      );
    } finally {
      _ownedDialog = false;
      if (mounted) {
        _syncActive(_resumed && (ModalRoute.isCurrentOf(context) ?? true));
      }
    }
  }

  Future<({DateTime opensAt, DateTime closesAt})?> _pickSchedule(
    BuildContext context,
  ) async {
    final now = DateTime.now();
    final openDate = await showCatchDatePicker(
      copy: catchDatePickerCopy(context.l10n),
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (!context.mounted || openDate == null) return null;
    final openTime = await showCatchTimePicker(
      copy: catchTimePickerCopy(context.l10n),
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (!context.mounted || openTime == null) return null;
    final closeDate = await showCatchDatePicker(
      copy: catchDatePickerCopy(context.l10n),
      context: context,
      initialDate: openDate,
      firstDate: openDate,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (!context.mounted || closeDate == null) return null;
    final closeTime = await showCatchTimePicker(
      copy: catchTimePickerCopy(context.l10n),
      context: context,
      initialTime: openTime,
    );
    if (!context.mounted || closeTime == null) return null;
    return (
      opensAt: DateTime(
        openDate.year,
        openDate.month,
        openDate.day,
        openTime.hour,
        openTime.minute,
      ),
      closesAt: DateTime(
        closeDate.year,
        closeDate.month,
        closeDate.day,
        closeTime.hour,
        closeTime.minute,
      ),
    );
  }

  Future<void> _messageAction(
    EventChatState reviewed,
    EventChatMessage message,
    EventChatSafetyAction action,
  ) async {
    if (!_begins()) return;
    final l = context.l10n;
    EventChatReportReason? reason;
    if (action == EventChatSafetyAction.report) {
      reason = await _ask(
        () => showCatchSelectionSheet<EventChatReportReason?>(
          context: context,
          title: l.eventChatReport,
          subtitle: l.eventChatReportDisclosure,
          value: null,
          items: [
            CatchSelectionMenuItem(
              value: EventChatReportReason.harassment,
              label: l.eventChatReportHarassment,
            ),
            CatchSelectionMenuItem(
              value: EventChatReportReason.spam,
              label: l.eventChatReportSpam,
            ),
            CatchSelectionMenuItem(
              value: EventChatReportReason.inappropriate,
              label: l.eventChatReportInappropriate,
            ),
            CatchSelectionMenuItem(
              value: EventChatReportReason.other,
              label: l.eventChatReportOther,
            ),
          ],
        ),
      );
      if (reason == null) return;
    } else {
      final confirmed = await _ask(
        () => showCatchConfirmDialog(
          context: context,
          copy: catchDialogCopy(l),
          title: action == EventChatSafetyAction.block
              ? l.eventChatBlock
              : l.eventChatRemove,
          message: action == EventChatSafetyAction.block
              ? l.eventChatBlockDisclosure
              : l.eventChatRemoveDisclosure,
          confirmLabel: action == EventChatSafetyAction.block
              ? l.eventChatBlock
              : l.eventChatRemove,
          danger: true,
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted || ref.read(uidProvider).asData?.value != reviewed.uid) return;
    final saved = await _controller.actOnMessage(
      message,
      action,
      reviewedUid: reviewed.uid,
      reason: reason,
    );
    if (!mounted ||
        ref.read(uidProvider).asData?.value != reviewed.uid ||
        !saved) {
      return;
    }
    if (action != EventChatSafetyAction.report) {
      setState(() {
        _replyId = null;
        _reactionId = null;
      });
    }
    showCatchNotice(context, switch (action) {
      EventChatSafetyAction.report => l.eventChatReported,
      EventChatSafetyAction.block => l.eventChatBlocked,
      EventChatSafetyAction.remove => l.eventChatRemoved,
    });
  }

  /// The event chat route's query, passed on to the screens it opens; none
  /// beside the Chats list, which is another route.
  Map<String, String> _routeQuery(BuildContext context) => widget.embedded
      ? const {}
      : GoRouterState.of(context).uri.queryParameters;

  @override
  Widget build(BuildContext context) {
    final provider = eventChatControllerProvider(widget.eventId);
    final value = ref.watch(provider);
    final display = catchAsyncStateFromAsyncValue(value);
    final current = display.isSettledData ? display.value : null;
    _syncActive(
      _resumed && ((ModalRoute.isCurrentOf(context) ?? true) || _ownedDialog),
    );
    ref.listen(uidProvider, (before, after) {
      if (before?.asData?.value != after.asData?.value) {
        _draft.clear();
        setState(() {
          _replyId = null;
          _reactionId = null;
          _announcement = false;
          _scheduleRefused = false;
        });
      }
    });
    final l = context.l10n;
    // The person's own choices first, then what a host does to the room.
    final menu = current == null
        ? null
        : CatchActionMenu<VoidCallback>(
            key: const ValueKey<String>('event-chat-menu'),
            tooltip: l.chatsChatScreenTooltipChatActions,
            onSelected: (run) => run(),
            items: [
              CatchActionMenuItem(
                value: () => unawaited(
                  context.pushNamed(
                    Routes.eventProfileSharingScreen.name,
                    pathParameters: {'eventId': widget.eventId},
                    queryParameters: _routeQuery(context),
                  ),
                ),
                label: l.eventProfileMine,
                icon: CatchIcons.person,
              ),
              for (final (group, actions) in [
                _memberActions(current.access),
                _manageActions(current.access),
              ].indexed)
                for (final (index, action) in actions.indexed)
                  CatchActionMenuItem(
                    value: () =>
                        unawaited(_handleAccessAction(action, current.uid)),
                    label: _accessActionLabel(l, current.access, action),
                    icon: _accessActionIcon(action),
                    startsSection: group == 1 && index == 0,
                    isDestructive: action == EventChatAction.archive,
                  ),
            ],
          );
    final canSeePeople = current?.access.canReadMessages == true;
    final openPeople = !canSeePeople
        ? null
        : () => context.pushNamed(
            Routes.eventChatParticipantsScreen.name,
            pathParameters: {'eventId': widget.eventId},
            queryParameters: _routeQuery(context),
          );
    final people = canSeePeople
        ? CatchIconAction.toolbar(
            key: const ValueKey<String>('event-chat-participants'),
            tooltip: l.eventChatParticipantsTitle,
            icon: CatchIcons.people,
            onPressed: openPeople,
          )
        : null;
    final title = current?.access.title ?? l.eventChatTitle;
    final kicker = current == null
        ? null
        : eventChatScheduleLine(context, current.access);
    final body = CatchAsyncBoundary<EventChatState>(
      value: value,
      retainDataOn: const {},
      loadingBuilder: (_) => const ChatLoadingBody(),
      errorBuilder: (context, error, _, onRetry) => CatchErrorState(
        title: l.eventChatFailed,
        message: appErrorMessage(error, l10n: l),
        retryLabel: l.sharedActionTryAgain,
        onRetry: onRetry,
      ),
      onRetry: () => unawaited(_controller.refresh()),
      builder: (context, state) => EventChatPageBody(
        state: state,
        draft: _draft,
        scrollController: _scroll,
        now: DateTime.now(),
        replyId: _replyId,
        reactionId: _reactionId,
        announcement: _announcement,
        notice: switch (state.failure) {
          _ when _scheduleRefused => l.eventChatInvalidSchedule,
          final failure? => appErrorMessage(
            failure,
            l10n: l,
            context: AppErrorContext.chat,
          ),
          null => null,
        },
        onAnnouncementChanged: (value) => setState(() => _announcement = value),
        onSend: () => unawaited(_send(state.uid)),
        onMessageAction: (message, action) =>
            unawaited(_messageAction(state, message, action)),
        onViewProfile: (uid) => context.pushNamed(
          Routes.eventParticipantProfileScreen.name,
          pathParameters: {'eventId': widget.eventId, 'participantUid': uid},
        ),
        onLoadEarlier: () => unawaited(_controller.loadEarlier()),
        onAction: (action) => unawaited(_handleAccessAction(action, state.uid)),
        onReviewProfile: AppConfig.appRole.isHost
            ? null
            : () => context.pushNamed(Routes.formProfilesScreen.name),
        onReply: (id) => setState(() {
          _replyId = id;
          _reactionId = null;
        }),
        onShowReactions: (id) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _reactionId = id);
        },
        onReaction: (message, reaction) {
          if (!_begins()) return;
          setState(() => _reactionId = null);
          unawaited(
            _controller.react(message, reaction, reviewedUid: state.uid),
          );
        },
      ),
    );

    // Beside the inbox the pane header stands in for the top bar.
    if (widget.embedded) {
      final access = current?.access;
      return CatchScreen.fixed(
        key: const ValueKey<String>('event-chat-pane'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CatchPageBody(
              child: CatchPaneHeader(
                key: const ValueKey<String>('event-chat-pane-header'),
                title: title,
                kicker: l.eventChatGroupKicker,
                note: kicker,
                trailing: CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  align: CatchStackAlign.center,
                  children: [
                    if (access != null)
                      CatchButton(
                        label: l.eventChatSeeEvent,
                        variant: CatchButtonVariant.secondary,
                        size: CatchButtonSize.sm,
                        onPressed: () => context.pushNamed(
                          AppConfig.appRole.isHost
                              ? Routes.hostAppEventDetailScreen.name
                              : Routes.dashboardEventDetailScreen.name,
                          pathParameters: {
                            'organizerId': access.organizerId,
                            'eventId': access.eventId,
                          },
                        ),
                      ),
                    ?people,
                    ?menu,
                  ],
                ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return CatchRoot(
      child: CatchScreen.thread(
        key: const ValueKey<String>('event-chat-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: title,
          status: kicker,
          // The name opens who is here, so the bar needs no icon for it.
          identity: CatchTopBarIdentity(
            name: title,
            label: l.eventChatParticipantsTitle,
            onPressed: openPeople,
          ),
          back: const CatchTopBarBack(),
          actions: [?menu],
        ),
        body: body,
      ),
    );
  }
}

/// The member's own moves: mute or unmute, and leave.
List<EventChatAction> _memberActions(EventChatAccess access) => [
  if (access.hasJoined) ...[
    access.notificationsMuted ? EventChatAction.unmute : EventChatAction.mute,
    EventChatAction.leave,
  ],
];

/// A host's moves on the room, which are for everyone in it: open or close,
/// schedule, pause, announcements only or resume, and archive.
List<EventChatAction> _manageActions(EventChatAccess access) => [
  if (access.canManage && access.roomStatus != 'archived') ...[
    access.isRoomOpen ? EventChatAction.close : EventChatAction.open,
    EventChatAction.schedule,
    if (access.roomStatus == 'open' || access.roomStatus == 'announcementsOnly')
      EventChatAction.pause,
    if (access.roomStatus == 'open' || access.roomStatus == 'paused')
      EventChatAction.announcementsOnly,
    if (access.roomStatus == 'paused' ||
        access.roomStatus == 'announcementsOnly')
      EventChatAction.resume,
    EventChatAction.archive,
  ],
];

String _accessActionLabel(
  AppLocalizations l,
  EventChatAccess access,
  EventChatAction action,
) => switch (action) {
  EventChatAction.leave => l.eventChatLeave,
  EventChatAction.mute => l.eventChatMute,
  EventChatAction.unmute => l.eventChatUnmute,
  EventChatAction.open => l.eventChatOpen,
  EventChatAction.close => l.eventChatClose,
  EventChatAction.schedule => l.eventChatSchedule,
  EventChatAction.pause => l.eventChatPause,
  EventChatAction.announcementsOnly => l.eventChatAnnouncementsOnly,
  EventChatAction.resume => l.eventChatResume,
  EventChatAction.archive => l.eventChatArchive,
  EventChatAction.join => l.eventChatJoin,
};

IconData _accessActionIcon(EventChatAction action) => switch (action) {
  EventChatAction.leave => CatchIcons.signOut,
  EventChatAction.mute => CatchIcons.notificationsOff,
  EventChatAction.unmute => CatchIcons.notifications,
  EventChatAction.open => CatchIcons.unlocked,
  EventChatAction.close => CatchIcons.locked,
  EventChatAction.schedule => CatchIcons.time,
  EventChatAction.pause => CatchIcons.pause,
  EventChatAction.announcementsOnly => CatchIcons.announce,
  EventChatAction.resume => CatchIcons.play,
  EventChatAction.archive => CatchIcons.archive,
  EventChatAction.join => CatchIcons.chat,
};

/// The room's schedule for the top bar: when it opens, how long it stays
/// open, or that it is read-only now.
String? eventChatScheduleLine(BuildContext context, EventChatAccess access) {
  final l = context.l10n;
  final opensAt = access.opensAtMillis;
  final closesAt = access.closesAtMillis;
  String day(int millis) => AppTimeFormatters.weekdayDayMonth(
    DateTime.fromMillisecondsSinceEpoch(millis),
  );
  if (!access.isRoomOpen) {
    if (access.roomStatus == 'closed' || access.roomStatus == 'archived') {
      return l.eventChatReadOnlyKicker;
    }
    return opensAt == null ? null : l.eventChatOpensOn(date: day(opensAt));
  }
  return closesAt == null ? null : l.eventChatOpenUntil(date: day(closesAt));
}
