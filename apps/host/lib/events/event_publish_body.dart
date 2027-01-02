import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The questions this page asks; each says by itself what did not save.
enum HostEventPublishPart { finding, booking, guests }

/// Who can see and book: everyone, people with the link, or only the
/// organizer's team while the event is unpublished; who can book; and the
/// guest settings. A choice saves as soon as it is made.
class HostEventPublishBody extends StatelessWidget {
  const HostEventPublishBody({
    super.key,
    required this.state,
    required this.onVisibility,
    required this.onRetry,
    this.onBookingMode,
    this.onShowGuestList,
    this.onHidePrice,
    this.failures = const {},
  });

  final HostEventPublishState state;
  final ValueChanged<HostEventVisibility> onVisibility;
  final ValueChanged<HostEventBookingMode>? onBookingMode;
  final ValueChanged<bool>? onShowGuestList;
  final ValueChanged<bool>? onHidePrice;
  final VoidCallback onRetry;

  /// Why the last answer to a question was not saved.
  final Map<HostEventPublishPart, Object> failures;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostEventPublishState>(
      lane: CatchPageBodySize.reading,
      data: switch (state.status) {
        HostEventPublishStatus.loading => const CatchData.loading(),
        HostEventPublishStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostEventsWorkspaceErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        ),
        HostEventPublishStatus.missing => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.eventUnavailable,
            title: l10n.hostEventsPublishPendingTitle,
            message: l10n.hostEventsPublishPendingBody,
          ),
        ),
        HostEventPublishStatus.ready => CatchData.ready(state),
      },
      sample: const HostEventPublishState(status: HostEventPublishStatus.ready),
      sectionsBuilder: (state) {
        final failed = {
          for (final MapEntry(key: part, value: error) in failures.entries)
            part: CatchLocalizedErrorBanner(
              error,
              key: ValueKey<String>('host-event-publish-error-${part.name}'),
              context: AppErrorContext.event,
            ),
        };
        final visibility = state.visibility;
        final lock = state.publishLock;
        final booking = state.bookingMode ?? HostEventBookingMode.anyone;
        final bookingLock = state.bookingLock;
        final bookingError = state.bookingError;
        final onBookingMode = this.onBookingMode;
        final onShowGuestList = this.onShowGuestList;
        final onHidePrice = this.onHidePrice;
        return [
          CatchSection(
            title: l10n.hostEventsPublishWhoCanFind,
            footer: lock == null
                ? null
                : CatchText(
                    switch (lock) {
                      HostEventPublishLock.canceled =>
                        l10n.hostEventsPublishLockCanceled,
                      HostEventPublishLock.started =>
                        l10n.hostEventsPublishLockStarted,
                      HostEventPublishLock.organizerPage =>
                        l10n.hostEventsPublishLockPage,
                      HostEventPublishLock.details =>
                        l10n.hostEventsPublishNotReady,
                    },
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            children: [
              ?failed[HostEventPublishPart.finding],
              for (final (choice, title, support) in [
                (
                  HostEventVisibility.everyone,
                  l10n.hostEventsPublishEveryone,
                  l10n.hostEventsPublishEveryoneBody,
                ),
                (
                  HostEventVisibility.link,
                  l10n.hostEventSettingsLinkTitle,
                  l10n.hostEventSettingsLinkBody,
                ),
                (
                  HostEventVisibility.team,
                  l10n.hostEventsPublishTeam,
                  l10n.hostEventsPublishTeamBody,
                ),
              ])
                CatchChoiceRow(
                  key: ValueKey<String>('host-event-publish-${choice.name}'),
                  title: title,
                  support: support,
                  selected: visibility == choice,
                  onTap: lock == null && visibility != choice
                      ? () => onVisibility(choice)
                      : null,
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostEventSettingsWhoCanBook,
            footer: bookingLock != null
                ? CatchText(
                    switch (bookingLock) {
                      HostEventBookingLock.canceled =>
                        l10n.hostEventsPublishBookingCanceled,
                      HostEventBookingLock.over =>
                        l10n.hostEventsPublishBookingOver,
                      HostEventBookingLock.soldElsewhere =>
                        l10n.hostEventsPublishBookingElsewhere,
                    },
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  )
                : bookingError == null
                ? null
                : CatchLocalizedErrorBanner(
                    bookingError,
                    key: const ValueKey<String>(
                      'host-event-publish-booking-error',
                    ),
                    context: AppErrorContext.event,
                    onRetry: onRetry,
                  ),
            children: [
              ?failed[HostEventPublishPart.booking],
              for (final (key, mode, title, support) in [
                (
                  'anyone',
                  HostEventBookingMode.anyone,
                  l10n.hostEventSettingsAnyone,
                  l10n.hostEventSettingsAnyoneBody,
                ),
                (
                  'followers',
                  HostEventBookingMode.followersFirst,
                  l10n.hostEventSettingsFollowersFirst,
                  l10n.hostEventSettingsFollowersFirstBody,
                ),
                (
                  'ask',
                  HostEventBookingMode.askFirst,
                  l10n.hostEventSettingsAskFirst,
                  l10n.hostEventSettingsAskFirstBody,
                ),
              ])
                CatchChoiceRow(
                  key: ValueKey<String>('host-event-publish-book-$key'),
                  title: title,
                  support: support,
                  selected: booking == mode,
                  onTap:
                      bookingLock == null &&
                          bookingError == null &&
                          booking != mode &&
                          onBookingMode != null
                      ? () => onBookingMode(mode)
                      : null,
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostEventsPublishGuestsSee,
            children: [
              ?failed[HostEventPublishPart.guests],
              CatchSettingRow(
                key: const ValueKey<String>('host-event-publish-guest-list'),
                title: l10n.hostEventSettingsShowGuestList,
                support: l10n.hostEventSettingsShowGuestListBody,
                value: state.showGuestList,
                onChanged: onShowGuestList == null
                    ? null
                    : (on) => onShowGuestList(on),
              ),
              CatchSettingRow(
                key: const ValueKey<String>('host-event-publish-hide-price'),
                title: l10n.hostEventSettingsHidePrice,
                value: state.priceHiddenUntilBookingOpens,
                onChanged: onHidePrice == null ? null : (on) => onHidePrice(on),
              ),
            ],
          ),
        ];
      },
    );
  }
}
