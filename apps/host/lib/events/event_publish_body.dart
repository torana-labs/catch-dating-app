import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
    this.saving = false,
  });

  final HostEventPublishState state;
  final ValueChanged<HostEventVisibility> onVisibility;
  final ValueChanged<HostEventBookingMode>? onBookingMode;
  final ValueChanged<bool>? onShowGuestList;
  final ValueChanged<bool>? onHidePrice;
  final VoidCallback onRetry;

  /// A choice is being saved, so the next one waits.
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostEventPublishStatus.loading:
        return const CatchPageBody.screen(child: CatchLoadingIndicator());
      case HostEventPublishStatus.error:
        return CatchPageBody.screen(
          child: CatchErrorState(
            title: l10n.hostEventsWorkspaceErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        );
      case HostEventPublishStatus.missing:
        return CatchPageBody.screen(
          child: CatchEmptyState(
            icon: CatchIcons.eventUnavailable,
            title: l10n.hostEventsPublishPendingTitle,
            message: l10n.hostEventsPublishPendingBody,
          ),
        );
      case HostEventPublishStatus.ready:
        break;
    }
    final visibility = state.visibility;
    final lock = state.publishLock;
    final booking = state.bookingMode ?? HostEventBookingMode.anyone;
    final bookingLock = state.bookingLock;
    final bookingError = state.bookingError;
    final onBookingMode = this.onBookingMode;
    final onShowGuestList = this.onShowGuestList;
    final onHidePrice = this.onHidePrice;
    return CatchPageBody.sections([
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
              contractExemption:
                  'A publication choice committed by its own command.',
              onTap: lock == null && visibility != choice
                  ? () => _pick(() => onVisibility(choice))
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
                key: const ValueKey<String>('host-event-publish-booking-error'),
                context: AppErrorContext.event,
                onRetry: onRetry,
              ),
        children: [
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
              contractExemption:
                  'A booking choice committed by its own command.',
              onTap:
                  bookingLock == null &&
                      bookingError == null &&
                      booking != mode &&
                      onBookingMode != null
                  ? () => _pick(() => onBookingMode(mode))
                  : null,
            ),
        ],
      ),
      CatchSection(
        title: l10n.hostEventsPublishGuestsSee,
        children: [
          CatchSettingRow(
            key: const ValueKey<String>('host-event-publish-guest-list'),
            title: l10n.hostEventSettingsShowGuestList,
            support: l10n.hostEventSettingsShowGuestListBody,
            value: state.showGuestList,
            contractExemption:
                'An event setting committed by the publication command.',
            onChanged: onShowGuestList == null
                ? null
                : (on) => _pick(() => onShowGuestList(on)),
          ),
          CatchSettingRow(
            key: const ValueKey<String>('host-event-publish-hide-price'),
            title: l10n.hostEventSettingsHidePrice,
            value: state.priceHiddenUntilBookingOpens,
            contractExemption:
                'An event setting committed by the publication command.',
            onChanged: onHidePrice == null
                ? null
                : (on) => _pick(() => onHidePrice(on)),
          ),
        ],
      ),
    ]);
  }

  /// One choice saves at a time. The others keep their looks while it does,
  /// so nothing on the page fades and comes back.
  void _pick(VoidCallback save) {
    if (!saving) save();
  }
}
