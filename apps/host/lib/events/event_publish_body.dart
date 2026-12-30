import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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

  /// The publication command is on its way.
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostEventPublishStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.form),
        );
      case HostEventPublishStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error!,
            context: AppErrorContext.event,
            title: l10n.loadFailedThisEvent,
            onRetry: onRetry,
          ),
        );
      case HostEventPublishStatus.missing:
        return CatchPageBody.screen(
          child: CatchStatusState.working(
            title: l10n.emptyWhoCanSeeItTitle,
            message: l10n.emptyWhoCanSeeItBody,
          ),
        );
      case HostEventPublishStatus.ready:
        break;
    }
    final canChoose = !saving && state.setupRevision != null;
    final visibility = state.visibility;
    final canReach = state.published || state.canPublish;
    VoidCallback? pick(HostEventVisibility choice) {
      if (!canChoose || visibility == choice) return null;
      if (choice != HostEventVisibility.team && !canReach) return null;
      return () => onVisibility(choice);
    }

    final canBook = canChoose && state.canChangeBooking;
    VoidCallback? book(HostEventBookingMode mode) =>
        canBook && state.bookingMode != mode && onBookingMode != null
        ? () => onBookingMode!(mode)
        : null;
    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.hostEventsPublishWhoCanFind,
                variant: CatchTextVariant.labelAction,
              ),
              CatchChoiceTile(
                key: const ValueKey<String>('host-event-publish-everyone'),
                variant: CatchChoiceTileVariant.row,
                title: l10n.hostEventsPublishEveryone,
                subtitle: canReach
                    ? l10n.hostEventsPublishEveryoneBody
                    : l10n.hostEventsPublishNotReady,
                selected: visibility == HostEventVisibility.everyone,
                contractExemption:
                    'A publication choice committed by its own command.',
                onTap: pick(HostEventVisibility.everyone),
              ),
              CatchChoiceTile(
                key: const ValueKey<String>('host-event-publish-link'),
                variant: CatchChoiceTileVariant.row,
                title: context.l10n.hostEventSettingsLinkTitle,
                subtitle: canReach
                    ? context.l10n.hostEventSettingsLinkBody
                    : l10n.hostEventsPublishNotReady,
                selected: visibility == HostEventVisibility.link,
                contractExemption:
                    'A publication choice committed by its own command.',
                onTap: pick(HostEventVisibility.link),
              ),
              CatchChoiceTile(
                key: const ValueKey<String>('host-event-publish-team'),
                variant: CatchChoiceTileVariant.row,
                title: l10n.hostEventsPublishTeam,
                subtitle: l10n.hostEventsPublishTeamBody,
                selected: visibility == HostEventVisibility.team,
                contractExemption:
                    'A publication choice committed by its own command.',
                onTap: pick(HostEventVisibility.team),
              ),
            ],
          ),
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                context.l10n.hostEventSettingsWhoCanBook,
                variant: CatchTextVariant.labelAction,
              ),
              // Changing who can book starts from the organizer's defaults.
              if (state.bookingError != null)
                CatchSection.failed(
                  key: const ValueKey<String>(
                    'host-event-publish-booking-error',
                  ),
                  message: l10n.loadFailedYourDefaults,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: onRetry,
                ),
              CatchChoiceTile(
                key: const ValueKey<String>('host-event-publish-book-anyone'),
                variant: CatchChoiceTileVariant.row,
                title: context.l10n.hostEventSettingsAnyone,
                subtitle: context.l10n.hostEventSettingsAnyoneBody,
                selected:
                    state.bookingMode == null ||
                    state.bookingMode == HostEventBookingMode.anyone,
                contractExemption:
                    'A booking choice committed by its own command.',
                onTap: book(HostEventBookingMode.anyone),
              ),
              CatchChoiceTile(
                key: const ValueKey<String>(
                  'host-event-publish-book-followers',
                ),
                variant: CatchChoiceTileVariant.row,
                title: context.l10n.hostEventSettingsFollowersFirst,
                subtitle: context.l10n.hostEventSettingsFollowersFirstBody,
                selected:
                    state.bookingMode == HostEventBookingMode.followersFirst,
                contractExemption:
                    'A booking choice committed by its own command.',
                onTap: book(HostEventBookingMode.followersFirst),
              ),
              CatchChoiceTile(
                key: const ValueKey<String>('host-event-publish-book-ask'),
                variant: CatchChoiceTileVariant.row,
                title: context.l10n.hostEventSettingsAskFirst,
                subtitle: context.l10n.hostEventSettingsAskFirstBody,
                selected: state.bookingMode == HostEventBookingMode.askFirst,
                contractExemption:
                    'A booking choice committed by its own command.',
                onTap: book(HostEventBookingMode.askFirst),
              ),
            ],
          ),
          CatchStack(
            gap: CatchStackGap.none,
            children: [
              CatchIndexRow(
                title: context.l10n.hostEventSettingsShowGuestList,
                subtitle: context.l10n.hostEventSettingsShowGuestListBody,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>(
                      'host-event-publish-guest-list',
                    ),
                    value: state.showGuestList,
                    semanticLabel: context.l10n.hostEventSettingsShowGuestList,
                    contractExemption:
                        'An event setting committed by the publication command.',
                    onChanged: canChoose ? onShowGuestList : null,
                  ),
                ),
              ),
              CatchIndexRow(
                title: context.l10n.hostEventSettingsHidePrice,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>(
                      'host-event-publish-hide-price',
                    ),
                    value: state.priceHiddenUntilBookingOpens,
                    semanticLabel: context.l10n.hostEventSettingsHidePrice,
                    contractExemption:
                        'An event setting committed by the publication command.',
                    onChanged: canChoose ? onHidePrice : null,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
