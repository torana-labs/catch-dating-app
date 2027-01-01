import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat_participant.dart';
import 'package:catch_pages/chat/event_chat_participants_controller.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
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

  /// False once the app was left: a sheet with someone's name closes then.
  final ValueNotifier<bool> _sheetValid = ValueNotifier(true);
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
    _sheetValid.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _sheetValid.value = false;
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
            : CatchAsyncBody<EventChatParticipantsState>(
                value: value,
                retainDataOn: const {},
                sample: _sample,
                lane: CatchPageBodySize.reading,
                failed: l.eventChatParticipantsFailed,
                onRetry: () => unawaited(ref.read(provider.notifier).refresh()),
                emptyBuilder: (state) =>
                    state.page.items.isEmpty && state.page.nextCursor == null
                    ? CatchEmptyState(
                        icon: CatchIcons.people,
                        title: l.eventChatParticipantsEmpty,
                      )
                    : null,
                sectionsBuilder: (state) => [
                  CatchText(
                    l.eventChatParticipantsDescription,
                    tone: CatchTextTone.secondary,
                  ),
                  EventChatParticipantsRowList(
                    state: state,
                    onOpen: _openProfile,
                    onLoadMore: () =>
                        unawaited(ref.read(provider.notifier).loadMore()),
                    onManage: (person) =>
                        unawaited(_openActions(state, person)),
                  ),
                ],
              ),
      ),
    );
  }

  void _openProfile(String uid) => context.pushNamed(
    Routes.eventParticipantProfileScreen.name,
    pathParameters: {'eventId': widget.eventId, 'participantUid': uid},
    queryParameters: GoRouterState.of(context).uri.queryParameters,
  );

  /// What a host can do about [person]. The list stays read under the sheet,
  /// which closes by itself once the app is left, the account changes, or the
  /// person or the host's rights are no longer what was tapped.
  Future<void> _openActions(
    EventChatParticipantsState reviewed,
    EventChatParticipant person,
  ) async {
    final provider = eventChatParticipantsControllerProvider(widget.eventId);
    _ownedDialog = true;
    _dialogBackgrounded = false;
    _sheetValid.value = true;
    EventChatMemberAction? action;
    try {
      action = await showCatchBottomSheet<EventChatMemberAction>(
        context: context,
        builder: (_) => ValueListenableBuilder<bool>(
          valueListenable: _sheetValid,
          builder: (_, valid, _) => Consumer(
            builder: (sheetContext, ref, _) {
              final list = catchAsyncStateFromAsyncValue(ref.watch(provider));
              final account = catchAsyncStateFromAsyncValue(
                ref.watch(uidProvider),
              );
              // A list on its way says nothing yet.
              final holds =
                  list.isLoading ||
                  (list.isSettledData &&
                      list.value?.access?.canManage == true &&
                      list.value!.page.items.any(
                        (row) =>
                            row.uid == person.uid &&
                            row.membershipRevision == person.membershipRevision,
                      ));
              if (!valid ||
                  !holds ||
                  !account.isSettledData ||
                  account.value != reviewed.uid) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (sheetContext.mounted &&
                      ModalRoute.of(sheetContext)?.isCurrent == true) {
                    Navigator.of(sheetContext).pop();
                  }
                });
                return const SizedBox.shrink();
              }
              return EventChatMemberSheet(person: person);
            },
          ),
        ),
      );
    } finally {
      _ownedDialog = false;
      if (mounted) {
        _syncActive(_resumed && (ModalRoute.isCurrentOf(context) ?? true));
      }
    }
    if (!mounted || action == null || _dialogBackgrounded) return;
    if (action == EventChatMemberAction.viewProfile) {
      return _openProfile(person.uid);
    }
    await _manageMember(reviewed, person, action.name);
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

/// What a host can do about one person in the chat. The names of all but the
/// first are the server's.
enum EventChatMemberAction { viewProfile, remove, ban, reinstate }

/// Everyone in the room: each person's avatar, name and role or standing,
/// opening their event profile, or for a host what can be done about them.
/// More people load under the list.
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

  /// Opens what a host can do about someone who is not a host.
  final ValueChanged<EventChatParticipant>? onManage;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final manage = state.access?.canManage == true ? onManage : null;
    return CatchSection(
      empty: l.eventChatParticipantsContinue,
      more: state.page.nextCursor == null
          ? null
          : CatchSectionMore(
              label: l.eventChatParticipantsMore,
              onPressed: onLoadMore,
            ),
      children: [
        for (final person in state.page.items)
          CatchPersonRow(
            key: ValueKey('event-participant-${person.uid}'),
            name: person.displayName,
            support: switch ([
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
            onTap: manage != null && person.uid != state.uid && !person.isHost
                ? () => manage(person)
                : person.isJoined
                ? () => onOpen(person.uid)
                : null,
          ),
      ],
    );
  }
}

/// What a host can do about [person]: read what they share here, take them
/// out of the chat or let them join again. It closes with the one picked.
class EventChatMemberSheet extends StatelessWidget {
  const EventChatMemberSheet({super.key, required this.person});

  final EventChatParticipant person;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    void pick(EventChatMemberAction action) =>
        Navigator.of(context).pop(action);
    return CatchSheet.sections([
      CatchSection(
        children: [
          if (person.isJoined)
            CatchLinkRow(
              title: l.eventProfileView,
              onTap: () => pick(EventChatMemberAction.viewProfile),
            )
          else
            CatchLinkRow(
              title: l.eventChatReinstateMember,
              onTap: () => pick(EventChatMemberAction.reinstate),
            ),
          if (person.isJoined)
            CatchLinkRow(
              title: l.eventChatRemoveMember,
              destructive: true,
              onTap: () => pick(EventChatMemberAction.remove),
            ),
          if (!person.isBanned)
            CatchLinkRow(
              title: l.eventChatBanMember,
              destructive: true,
              onTap: () => pick(EventChatMemberAction.ban),
            ),
        ],
      ),
    ], title: person.displayName);
  }
}
