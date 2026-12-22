import 'package:catch_host_app/people/automations_controller.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _MessagesMenuItem { automations, whatsapp }

/// The Messages tab's three-dot menu: Automatic messages, with how many are
/// on once the rules are read, and WhatsApp settings.
class HostMessagesMenu extends ConsumerWidget {
  const HostMessagesMenu({super.key, required this.organizerId, this.now});

  final String organizerId;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final now = this.now ?? ref.read(appClockProvider).now();
    final on = ref.watch(
      hostAutomationsControllerProvider(
        organizerId,
        DateTime(now.year, now.month),
      ).select(
        (state) =>
            state.status == HostAutomationsStatus.ready ? state.onCount : null,
      ),
    );
    return CatchActionMenu<_MessagesMenuItem>(
      tooltip: l10n.hostMessagesMenu,
      variant: CatchIconActionVariant.plain,
      items: [
        CatchActionMenuItem<_MessagesMenuItem>(
          value: _MessagesMenuItem.automations,
          label: l10n.hostPeopleAutomationsTitle,
          sublabel: on == null
              ? null
              : l10n.hostMessagesAutomationsOn(count: '$on'),
          icon: CatchIcons.sync,
        ),
        CatchActionMenuItem<_MessagesMenuItem>(
          value: _MessagesMenuItem.whatsapp,
          label: l10n.hostMessagesWhatsappSettings,
          icon: CatchIcons.settings,
        ),
      ],
      onSelected: (item) => switch (item) {
        _MessagesMenuItem.automations => context.pushNamed(
          Routes.hostAudienceAutomationsScreen.name,
          queryParameters: {'organizerId': organizerId},
        ),
        _MessagesMenuItem.whatsapp => context.pushNamed(
          Routes.hostOrganizerMessagingScreen.name,
          pathParameters: {'organizerId': organizerId},
        ),
      },
    );
  }
}
