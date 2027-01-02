import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_commands_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show SelectionArea;

class EventRehearsalGuestLinkSection extends StatelessWidget {
  const EventRehearsalGuestLinkSection({
    super.key,
    required this.guestUrl,
    required this.isLoading,
    required this.onCopy,
    required this.onShare,
    required this.onRotate,
    this.error,
  });

  final String guestUrl;
  final bool isLoading;

  /// Why the last of its commands did not go through; it stays under them.
  final Object? error;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onRotate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostEventRehearsalGuestLinkTitle,
      footer: EventRehearsalCommandsBody(
        body: l10n.hostEventRehearsalGuestLinkBody,
        busy: isLoading,
        commands: [
          (
            id: 'practice.link.copy',
            label: l10n.hostEventRehearsalCopyLink,
            variant: CatchButtonVariant.secondary,
            onPressed: onCopy,
          ),
          (
            id: 'practice.link.share',
            label: l10n.hostEventRehearsalShareLink,
            variant: CatchButtonVariant.secondary,
            onPressed: onShare,
          ),
          (
            id: 'practice.link.replace',
            label: l10n.hostEventRehearsalRotateLink,
            variant: CatchButtonVariant.quiet,
            onPressed: onRotate,
          ),
        ],
        problem: switch (error) {
          null => null,
          final error => CatchLocalizedErrorBanner(
            error,
            context: AppErrorContext.event,
          ),
        },
      ),
      children: [
        CatchStack(
          align: CatchStackAlign.center,
          children: [
            CatchQrImage(
              value: guestUrl,
              semanticLabel: l10n.hostEventRehearsalGuestLinkTitle,
            ),
            SelectionArea(
              child: CatchText(
                guestUrl,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class EventRehearsalRunSection extends StatelessWidget {
  const EventRehearsalRunSection({
    super.key,
    required this.session,
    required this.isLoading,
    required this.onControl,
    this.error,
  });

  final EventRehearsalSession session;
  final bool isLoading;

  /// Why the last of its commands did not go through; it stays under them.
  final Object? error;
  final void Function(EventRehearsalControlAction action, int? minutes)
  onControl;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final main = switch (session.status) {
      EventRehearsalStatus.draft || EventRehearsalStatus.ready => (
        l10n.hostEventRehearsalStart,
        EventRehearsalControlAction.start,
        CatchButtonVariant.primary,
      ),
      EventRehearsalStatus.running => (
        l10n.hostEventRehearsalPause,
        EventRehearsalControlAction.pause,
        CatchButtonVariant.secondary,
      ),
      EventRehearsalStatus.paused => (
        l10n.hostEventRehearsalResume,
        EventRehearsalControlAction.resume,
        CatchButtonVariant.primary,
      ),
      EventRehearsalStatus.complete || EventRehearsalStatus.expired => null,
    };
    return CatchSection(
      title: l10n.hostEventRehearsalRunTitle,
      footer: EventRehearsalCommandsBody(
        busy: isLoading,
        commands: [
          if (main case (final label, final action, final variant))
            (
              id: 'practice.run.${action.name}',
              label: label,
              variant: variant,
              onPressed: () => onControl(action, null),
            ),
          if (session.hasStarted &&
              session.status != EventRehearsalStatus.complete)
            for (final (label, action, minutes, variant) in [
              (
                l10n.hostEventRehearsalPrevious,
                EventRehearsalControlAction.previous,
                null,
                CatchButtonVariant.quiet,
              ),
              (
                l10n.hostEventRehearsalNext,
                EventRehearsalControlAction.advance,
                null,
                CatchButtonVariant.secondary,
              ),
              (
                l10n.hostEventRehearsalAdvanceFive,
                EventRehearsalControlAction.advanceClock,
                5,
                CatchButtonVariant.secondary,
              ),
              (
                l10n.hostEventRehearsalAdvanceFifteen,
                EventRehearsalControlAction.advanceClock,
                15,
                CatchButtonVariant.secondary,
              ),
              (
                l10n.hostEventRehearsalComplete,
                EventRehearsalControlAction.complete,
                null,
                CatchButtonVariant.danger,
              ),
            ])
              (
                id: 'practice.run.${action.name}.$minutes',
                label: label,
                variant: variant,
                onPressed: () => onControl(action, minutes),
              ),
        ],
        problem: switch (error) {
          null => null,
          final error => CatchLocalizedErrorBanner(
            error,
            context: AppErrorContext.event,
          ),
        },
      ),
      children: [
        CatchFactRow(
          label: l10n.hostEventRehearsalMoment(
            current: session.activeStepIndex + 1,
            total: EventRehearsalGuestMoment.values.length,
          ),
          value: l10n.hostEventRehearsalClock(
            time: AppTimeFormatters.time(session.virtualNow),
          ),
        ),
      ],
    );
  }
}
