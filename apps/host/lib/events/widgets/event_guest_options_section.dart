import 'package:catch_formats/domain/event_run_settings.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What guests get from the event by itself: messages it can send the way it
/// runs, and whether they can add photos. Each switch saves on its own, since
/// both can change after guests have booked.
class HostEventGuestOptionsSection extends StatelessWidget {
  const HostEventGuestOptionsSection({
    super.key,
    required this.offered,
    required this.messages,
    required this.guestPhotos,
    required this.onChanged,
    this.saveError,
  });

  /// The messages an event run this way can send; empty while messages to
  /// guests are off.
  final Set<EventRunMessage> offered;
  final Set<EventRunMessage> messages;
  final bool guestPhotos;

  /// Null while a change is being saved.
  final void Function(
    Set<EventRunMessage> messages, {
    required bool guestPhotos,
  })?
  onChanged;

  /// Why the last change was not saved.
  final Object? saveError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onChanged = this.onChanged;
    final kept = messages.intersection(offered);
    return CatchSection(
      key: const ValueKey<String>('host-event-plan-guest-options'),
      title: l10n.hostGuestOptionsTitle,
      footer: saveError == null
          ? null
          : CatchLocalizedErrorBanner(
              saveError!,
              context: AppErrorContext.event,
            ),
      children: [
        for (final message in EventRunMessage.values)
          if (offered.contains(message))
            CatchSettingRow(
              key: ValueKey<String>('host-event-tell-${message.name}'),
              contractExemption:
                  'Saved in the guest options the callable checks.',
              title: switch (message) {
                EventRunMessage.start => l10n.hostGuestOptionsStart,
                EventRunMessage.upNext => l10n.hostGuestOptionsUpNext,
                EventRunMessage.results => l10n.hostGuestOptionsResults,
              },
              support: switch (message) {
                EventRunMessage.start => l10n.hostGuestOptionsStartBody,
                EventRunMessage.upNext => l10n.hostGuestOptionsUpNextBody,
                EventRunMessage.results => l10n.hostGuestOptionsResultsBody,
              },
              value: kept.contains(message),
              onChanged: onChanged == null
                  ? null
                  : (on) => onChanged(
                      on ? {...kept, message} : kept.difference({message}),
                      guestPhotos: guestPhotos,
                    ),
            ),
        CatchSettingRow(
          key: const ValueKey<String>('host-event-guest-photos'),
          contractExemption: 'Saved in the guest options the callable checks.',
          title: l10n.hostGuestOptionsPhotos,
          support: l10n.hostGuestOptionsPhotosBody,
          value: guestPhotos,
          onChanged: onChanged == null
              ? null
              : (on) => onChanged(kept, guestPhotos: on),
        ),
      ],
    );
  }
}
