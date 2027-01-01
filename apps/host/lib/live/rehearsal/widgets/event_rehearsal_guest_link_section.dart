import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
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
  Widget build(BuildContext context) => CatchSection(
    title: context.l10n.hostEventRehearsalGuestLinkTitle,
    footer: switch (error) {
      null => null,
      final error => CatchLocalizedErrorBanner(
        error,
        context: AppErrorContext.event,
      ),
    },
    children: [
      CatchField.control(
        copy: catchFieldCopy(context.l10n),
        title: context.l10n.hostEventRehearsalGuestLinkTitle,
        body: context.l10n.hostEventRehearsalGuestLinkBody,
        icon: CatchIcons.qrCode,
        contractExemption:
            'The callable returns this opaque practice-only guest URL.',
        disclosureMode: CatchFieldMode.localExpanded,
        child: CatchStack(
          align: CatchStackAlign.start,
          children: [
            CatchQrImage(
              value: guestUrl,
              semanticLabel: context.l10n.hostEventRehearsalGuestLinkTitle,
            ),
            SelectionArea(
              child: CatchText(
                guestUrl,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              children: [
                CatchButton(
                  label: context.l10n.hostEventRehearsalCopyLink,
                  leading: CatchIcon(CatchIcons.copy),
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.secondary,
                  onPressed: isLoading ? null : onCopy,
                ),
                CatchButton(
                  label: context.l10n.hostEventRehearsalShareLink,
                  leading: CatchIcon(CatchIcons.share),
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.secondary,
                  onPressed: isLoading ? null : onShare,
                ),
                CatchButton(
                  label: context.l10n.hostEventRehearsalRotateLink,
                  leading: CatchIcon(CatchIcons.refresh),
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.quiet,
                  onPressed: isLoading ? null : onRotate,
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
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
    final formatter = DateFormat.jm(
      Localizations.localeOf(context).toLanguageTag(),
    );
    return CatchSection(
      title: context.l10n.hostEventRehearsalRunTitle,
      footer: switch (error) {
        null => null,
        final error => CatchLocalizedErrorBanner(
          error,
          context: AppErrorContext.event,
        ),
      },
      children: [
        CatchField.control(
          copy: catchFieldCopy(context.l10n),
          title: context.l10n.hostEventRehearsalMoment(
            current: session.activeStepIndex + 1,
            total: EventRehearsalGuestMoment.values.length,
          ),
          body: context.l10n.hostEventRehearsalClock(
            time: formatter.format(session.virtualNow),
          ),
          icon: CatchIcons.timer,
          contractExemption:
              'Virtual rehearsal clock controls are callable-owned commands.',
          disclosureMode: CatchFieldMode.localExpanded,
          child: CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              ...switch (session.status) {
                EventRehearsalStatus.draft || EventRehearsalStatus.ready => [
                  CatchButton(
                    label: context.l10n.hostEventRehearsalStart,
                    size: CatchButtonSize.md,
                    status: isLoading
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: isLoading
                        ? null
                        : () => onControl(
                            EventRehearsalControlAction.start,
                            null,
                          ),
                  ),
                ],
                EventRehearsalStatus.running => [
                  CatchButton(
                    label: context.l10n.hostEventRehearsalPause,
                    size: CatchButtonSize.md,
                    variant: CatchButtonVariant.secondary,
                    status: isLoading
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: isLoading
                        ? null
                        : () => onControl(
                            EventRehearsalControlAction.pause,
                            null,
                          ),
                  ),
                ],
                EventRehearsalStatus.paused => [
                  CatchButton(
                    label: context.l10n.hostEventRehearsalResume,
                    size: CatchButtonSize.md,
                    status: isLoading
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: isLoading
                        ? null
                        : () => onControl(
                            EventRehearsalControlAction.resume,
                            null,
                          ),
                  ),
                ],
                EventRehearsalStatus.complete ||
                EventRehearsalStatus.expired => <Widget>[],
              },
              if (session.hasStarted &&
                  session.status != EventRehearsalStatus.complete) ...[
                CatchButton(
                  label: context.l10n.hostEventRehearsalPrevious,
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.quiet,
                  status: isLoading
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: isLoading
                      ? null
                      : () => onControl(
                          EventRehearsalControlAction.previous,
                          null,
                        ),
                ),
                CatchButton(
                  label: context.l10n.hostEventRehearsalNext,
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.secondary,
                  status: isLoading
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: isLoading
                      ? null
                      : () => onControl(
                          EventRehearsalControlAction.advance,
                          null,
                        ),
                ),
                CatchButton(
                  label: context.l10n.hostEventRehearsalAdvanceFive,
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.secondary,
                  onPressed: isLoading
                      ? null
                      : () => onControl(
                          EventRehearsalControlAction.advanceClock,
                          5,
                        ),
                ),
                CatchButton(
                  label: context.l10n.hostEventRehearsalAdvanceFifteen,
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.secondary,
                  onPressed: isLoading
                      ? null
                      : () => onControl(
                          EventRehearsalControlAction.advanceClock,
                          15,
                        ),
                  semanticsLabel: context.l10n.hostEventRehearsalAdvanceFifteen,
                ),
                CatchButton(
                  label: context.l10n.hostEventRehearsalComplete,
                  size: CatchButtonSize.md,
                  variant: CatchButtonVariant.danger,
                  status: isLoading
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: isLoading
                      ? null
                      : () => onControl(
                          EventRehearsalControlAction.complete,
                          null,
                        ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
