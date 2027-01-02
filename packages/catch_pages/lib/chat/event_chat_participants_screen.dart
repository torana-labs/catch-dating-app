import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat_participant.dart';
import 'package:catch_pages/chat/event_chat_participants_controller.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class EventChatParticipantsScreen extends ConsumerStatefulWidget {
  const EventChatParticipantsScreen({super.key, required this.eventId});
  final String eventId;
  @override
  ConsumerState<EventChatParticipantsScreen> createState() =>
      _EventChatParticipantsScreenState();
}

class _EventChatParticipantsScreenState
    extends ConsumerState<EventChatParticipantsScreen>
    with WidgetsBindingObserver {
  bool _resumed = true;
  bool _ownedDialog = false;
  bool _dialogBackgrounded = false;
  bool? _active;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resumed =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _ownedDialog) {
      _dialogBackgrounded = true;
    }
    setState(() => _resumed = state == AppLifecycleState.resumed);
  }

  void _syncActive(bool active) {
    if (_active == active) {
      return;
    }
    _active = active;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _active != active) {
        return;
      }
      ref
          .read(
            eventChatParticipantsControllerProvider(widget.eventId).notifier,
          )
          .setForeground(active);
    });
  }

  Future<void> _manageMember(
    EventChatParticipantsState reviewed,
    EventChatParticipant person,
    String action,
  ) async {
    if (ref.read(uidProvider).asData?.value != reviewed.uid ||
        reviewed.access?.canManage != true) {
      return;
    }
    final l = context.l10n;
    final label = switch (action) {
      'remove' => l.eventChatRemoveMember,
      'ban' => l.eventChatBanMember,
      _ => l.eventChatReinstateMember,
    };
    final message = switch (action) {
      'remove' => l.eventChatRemoveMemberDisclosure,
      'ban' => l.eventChatBanMemberDisclosure,
      _ => l.eventChatReinstateMemberDisclosure,
    };
    _ownedDialog = true;
    _dialogBackgrounded = false;
    try {
      final confirmed = await showCatchConfirmDialog(
        context: context,
        copy: catchDialogCopy(l),
        title: label,
        message: message,
        confirmLabel: label,
        danger: action != 'reinstate',
      );
      if (confirmed != true ||
          !mounted ||
          _dialogBackgrounded ||
          !_resumed ||
          ref.read(uidProvider).asData?.value != reviewed.uid) {
        return;
      }
      final latest = ref
          .read(eventChatParticipantsControllerProvider(widget.eventId))
          .asData
          ?.value;
      if (latest?.access?.canManage != true ||
          !latest!.page.items.any(
            (row) =>
                row.uid == person.uid &&
                row.membershipRevision == person.membershipRevision,
          )) {
        return;
      }
      await ref
          .read(
            eventChatParticipantsControllerProvider(widget.eventId).notifier,
          )
          .manageMember(person, action);
    } finally {
      _ownedDialog = false;
      if (mounted) {
        _syncActive(_resumed && (ModalRoute.isCurrentOf(context) ?? true));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = eventChatParticipantsControllerProvider(widget.eventId);
    final value = ref.watch(provider);
    final presented = catchAsyncStateFromAsyncValue(value);
    final active =
        _resumed && ((ModalRoute.isCurrentOf(context) ?? true) || _ownedDialog);
    _syncActive(active);
    final l = context.l10n;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('event-chat-participants-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l.eventChatParticipantsTitle,
          back: const CatchTopBarBack(),
          actions: [
            CatchIconAction.toolbar(
              tooltip: l.eventChatRefresh,
              icon: CatchIcons.refresh,
              onPressed: !active || presented.isLoading
                  ? null
                  : () => unawaited(ref.read(provider.notifier).refresh()),
            ),
          ],
        ),
        body: !active
            ? const SizedBox.shrink()
            : CatchAsyncBoundary<EventChatParticipantsState>(
                value: value,
                retainDataOn: const {},
                onRetry: () => unawaited(ref.read(provider.notifier).refresh()),
                loadingBuilder: (_) => CatchPageBody.screen(
                  lane: CatchPageBodySize.reading,
                  child: CatchSkeleton.content(
                    child: EventChatParticipantsRowList(
                      state: _sample,
                      onOpen: (_) {},
                      onLoadMore: () {},
                    ),
                  ),
                ),
                errorBuilder: (context, error, _, onRetry) => CatchErrorState(
                  title: l.eventChatParticipantsFailed,
                  message: appErrorMessage(error, l10n: l),
                  retryLabel: l.sharedActionTryAgain,
                  onRetry: onRetry,
                ),
                builder: (context, state) =>
                    state.page.items.isEmpty && state.page.nextCursor == null
                    ? CatchEmptyState(
                        icon: CatchIcons.people,
                        title: l.eventChatParticipantsEmpty,
                      )
                    : CatchPageBody.screen(
                        lane: CatchPageBodySize.reading,
                        child: EventChatParticipantsRowList(
                          state: state,
                          onOpen: (uid) => context.pushNamed(
                            Routes.eventParticipantProfileScreen.name,
                            pathParameters: {
                              'eventId': widget.eventId,
                              'participantUid': uid,
                            },
                            queryParameters: GoRouterState.of(
                              context,
                            ).uri.queryParameters,
                          ),
                          onLoadMore: () =>
                              unawaited(ref.read(provider.notifier).loadMore()),
                          onManage: (person, action) =>
                              unawaited(_manageMember(state, person, action)),
                        ),
                      ),
              ),
      ),
    );
  }
}

final _sample = EventChatParticipantsState(
  uid: '',
  page: EventChatParticipantPage(
    items: [
      for (var person = 0; person < 6; person += 1)
        EventChatParticipant(
          uid: 'sample-$person',
          displayName: CatchSkeleton.samplePersonName,
          isHost: false,
        ),
    ],
    nextCursor: null,
  ),
);

/// Everyone in the room: each person's avatar, name and role or standing,
/// opening their event profile; a host can remove, ban or reinstate from
/// each row. More people load under the list.
class EventChatParticipantsRowList extends StatelessWidget {
  const EventChatParticipantsRowList({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onLoadMore,
    this.onManage,
  });
  final EventChatParticipantsState state;
  final ValueChanged<String> onOpen;
  final VoidCallback onLoadMore;
  final void Function(EventChatParticipant, String)? onManage;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final canManage = state.access?.canManage == true && onManage != null;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        CatchText(
          l.eventChatParticipantsDescription,
          tone: CatchTextTone.secondary,
        ),
        CatchSection(
          empty: l.eventChatParticipantsContinue,
          more: state.page.nextCursor == null
              ? null
              : CatchSectionMore(
                  label: l.eventChatParticipantsMore,
                  onPressed: onLoadMore,
                ),
          children: [
            for (final person in state.page.items)
              CatchIndexRow(
                key: ValueKey('event-participant-${person.uid}'),
                leading: CatchAvatar.system(
                  size: CatchAvatarSize.md,
                  name: person.displayName,
                ),
                title: person.displayName,
                subtitle: switch ([
                  if (person.uid == state.uid) l.eventChatYou,
                  if (person.isRemoved)
                    l.eventChatMemberRemoved
                  else if (person.isBanned)
                    l.eventChatMemberBanned
                  else if (person.isHost)
                    l.eventChatParticipantHost,
                ]) {
                  [] => null,
                  final facts => facts.join(' · '),
                },
                titleMaxLines: 2,
                end: canManage && person.uid != state.uid && !person.isHost
                    ? CatchRowEnd.control(
                        CatchActionMenu<String>(
                          tooltip: l.eventChatMemberActions,
                          variant: CatchIconActionVariant.plain,
                          items: [
                            if (person.isJoined)
                              CatchActionMenuItem(
                                value: 'remove',
                                label: l.eventChatRemoveMember,
                                isDestructive: true,
                              ),
                            if (!person.isBanned)
                              CatchActionMenuItem(
                                value: 'ban',
                                label: l.eventChatBanMember,
                                isDestructive: true,
                              ),
                            if (!person.isJoined)
                              CatchActionMenuItem(
                                value: 'reinstate',
                                label: l.eventChatReinstateMember,
                              ),
                          ],
                          onSelected: (action) => onManage!(person, action),
                        ),
                      )
                    : person.isJoined
                    ? const CatchRowEnd.opens()
                    : const CatchRowEnd.none(),
                onTap: person.isJoined ? () => onOpen(person.uid) : null,
              ),
          ],
        ),
      ],
    );
  }
}
