import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/messages_body.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Filter messages: what to show and which event, one choice each. A choice
/// applies as it is tapped; Done only closes the sheet.
class HostMessagesFilterSheet extends StatelessWidget {
  const HostMessagesFilterSheet({
    super.key,
    required this.state,
    required this.onFilter,
    required this.onScope,
    required this.onDone,
  });

  final HostMessagesState state;
  final ValueChanged<HostMessagesFilter> onFilter;

  /// Picks an event, a program or General inquiries; null is every event.
  final ValueChanged<HostInboxScope?> onScope;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = state.scope;
    return CatchSheet.standard(
      title: l10n.hostMessagesFilterTitle,
      pinFooter: true,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-messages-filter-done'),
        label: l10n.hostMessagesFilterDone,
        role: CatchButtonEmphasis.dismiss,
        onPressed: onDone,
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchSection(
            kicker: l10n.hostPeopleShowLabel,
            children: [
              for (final filter in HostMessagesFilter.values)
                CatchMenuRow<HostMessagesFilter>.sheet(
                  key: ValueKey<String>('host-messages-filter-${filter.name}'),
                  item: CatchMenuItem<HostMessagesFilter>(
                    value: filter,
                    label: switch (filter) {
                      HostMessagesFilter.all => l10n.hostMessagesFilterAll,
                      HostMessagesFilter.unread
                          when state.status == HostMessagesStatus.ready &&
                              state.unreadCount > 0 =>
                        l10n.hostMessagesFilterUnread(
                          count: '${state.unreadCount}',
                        ),
                      HostMessagesFilter.unread =>
                        l10n.hostPeopleMessagesUnread,
                      HostMessagesFilter.tonight =>
                        l10n.hostMessagesFilterTonight,
                    },
                    selected: filter == state.filter,
                    variant: CatchMenuItemVariant.choice,
                  ),
                  onSelected: (value, _) => onFilter(value),
                ),
            ],
          ),
          CatchSection(
            kicker: l10n.hostPeopleComposeEvent,
            children: [
              for (final (choice, label, time) in [
                (null, l10n.hostTodayAllEvents, null),
                // The day and time tell two nights of one event apart.
                for (final event in state.scopes.events)
                  (
                    HostInboxScope.event(event.id),
                    event.title,
                    '${event.shortDateLabel} · ${event.compactTimeRangeLabel}',
                  ),
                for (final program in state.scopes.programs)
                  (
                    HostInboxScope.program(program.programId),
                    program.title,
                    null,
                  ),
                (
                  const HostInboxScope.general(),
                  l10n.hostsHostInboxScreenVisiblecopyGeneralInquiries,
                  null,
                ),
              ])
                CatchMenuRow<String>.sheet(
                  key: ValueKey<String>(
                    'host-messages-scope-${hostMessagesScopeKey(choice)}',
                  ),
                  item: CatchMenuItem<String>(
                    value: hostMessagesScopeKey(choice),
                    label: label,
                    sublabel: time,
                    selected: scope == choice,
                    variant: CatchMenuItemVariant.choice,
                  ),
                  onSelected: (_, _) => onScope(choice),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
