import 'package:catch_host_app/live/assistance/event_assistance_runtime_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_assistance_runtime_sender.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How updates reach guests: the senders the server uses, in its order, and
/// what still needs setup. There is nothing to pick here.
class EventAssistanceRuntimeChannelsSection extends StatelessWidget {
  const EventAssistanceRuntimeChannelsSection({
    super.key,
    required this.routes,
    required this.choices,
  });
  final List<AssistanceRuntimeRoute> routes;
  final List<AssistanceRuntimeSenderChoice> choices;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return CatchSection(
      title: l.eventAssistanceRuntimeChannels,
      note: l.eventAssistanceRuntimeChannelBody,
      children: [
        for (final (index, route) in routes.indexed)
          CatchFactRow(
            key: ValueKey('runtime.sender.$index'),
            label: runtimeOrderLabel(l, index),
            value: _label(l, route),
          ),
        for (final choice in choices)
          if (!choice.canSelect)
            CatchFactRow(
              label: runtimeSenderLabel(l, choice),
              value: runtimeSenderIssue(l, choice.availability),
            ),
      ],
    );
  }

  String _label(AppLocalizations l, AssistanceRuntimeRoute route) {
    final choice = choices
        .where((c) => c.route == route.route && c.senderId == route.senderId)
        .firstOrNull;
    return choice == null
        ? runtimeRouteLabel(l, route.route)
        : runtimeSenderLabel(l, choice);
  }
}
