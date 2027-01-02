import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/insights/host_event_coach_section.dart';
import 'package:catch_host_app/insights/host_event_report_state.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/host_event_review_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The event report in board order, under the screen's title card: the four
/// stats, the spotlight that brings the guests back to the next event, the pairs
/// who want to stay in touch, the post-event coach (or why it is withheld), what
/// guests said, the photos for guests, and the downloads.
class HostEventReportBody extends StatelessWidget {
  const HostEventReportBody({
    super.key,
    required this.state,
    this.onRetry,
    required this.onAllReviews,
    this.onReview,
    this.onInviteAll,
    this.inviting = false,
    this.inviteError,
    required this.onChoose,
    this.showsSales = true,
    this.downloads = HostEventReportDownload.values,
    required this.onDownload,
    this.downloadError,
    this.downloading = const {},
    this.photos,
  });

  final HostEventReportState state;

  /// Reads the report again after it failed.
  final VoidCallback? onRetry;
  final VoidCallback onAllReviews;

  /// Opens one review to reply to it; null leaves the rows still.
  final ValueChanged<Review>? onReview;

  /// Writes to everyone who came; null for someone who may not write to them.
  final VoidCallback? onInviteAll;
  final bool inviting;

  /// Why the message to everyone did not open.
  final Object? inviteError;

  /// Opens the list of people; null for someone who may not see it.
  final VoidCallback? onChoose;

  /// This viewer may see what tickets sold for. The server leaves the amount
  /// out for anyone else, and a 0 would say nothing was sold.
  final bool showsSales;

  /// The exports this viewer may have, in the order shown.
  final List<HostEventReportDownload> downloads;
  final ValueChanged<HostEventReportDownload> onDownload;

  /// Why the last download did not work.
  final Object? downloadError;

  /// The files on their way.
  final Set<HostEventReportDownload> downloading;

  /// The photos the host team shares with checked-in guests, after what
  /// guests said; null leaves them out.
  final Widget? photos;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostEventReportState>(
      data: switch (state.status) {
        HostEventReportStatus.loading => const CatchData.loading(),
        HostEventReportStatus.error => catchDataFailed(
          context,
          state.error!,
          failed: l10n.hostEventReportFailed,
          errorContext: AppErrorContext.event,
          onRetry: onRetry,
        ),
        HostEventReportStatus.content => CatchData.ready(state),
      },
      sample: HostEventReportState(
        status: HostEventReportStatus.loading,
        event: state.event,
        booked: 10,
        came: 10,
        newFaces: 10,
        reviews: [
          for (var review = 0; review < 2; review += 1)
            Review(
              id: 'sample-$review',
              organizerId: '',
              reviewerName: CatchSkeleton.samplePersonName,
              rating: 5,
              comment: CatchSkeleton.sampleDescriptionText,
              createdAt: DateTime(2026),
            ),
        ],
      ),
      sectionsBuilder: (state) {
        final came = state.came;
        final stayInTouch = state.stayInTouch;
        final next = state.nextEvent;
        final coach = state.coach;
        return [
          _HostEventReportStats(state: state, showsSales: showsSales),
          if (next != null &&
              came != null &&
              came > 0 &&
              (onInviteAll != null || onChoose != null))
            CatchSurface(
              key: const ValueKey<String>('host-event-report-bring-back'),
              block: CatchSurfaceBlock.spotlight,
              color: _spotlightColor(state.format),
              child: CatchStack(
                children: [
                  CatchText(
                    next.capacityLimit > 0
                        ? l10n.hostEventReportNextPlaces(
                            day: EventFormatters.longDate(next.localStartTime),
                            places: next.spotsRemaining,
                          )
                        : EventFormatters.longDate(next.localStartTime),
                    variant: CatchTextVariant.labelKicker,
                    tone: CatchTextTone.secondary,
                  ),
                  CatchText(
                    l10n.hostEventReportBringBackTitle(
                      count: came,
                      when: state.tonight ? 'tonight' : 'other',
                    ),
                    variant: CatchTextVariant.displaySm,
                  ),
                  CatchText(
                    l10n.hostEventReportBringBackBody(event: next.title),
                  ),
                  if (inviteError case final error?)
                    CatchLocalizedErrorBanner(
                      error,
                      context: AppErrorContext.organizer,
                    ),
                  switch ((onInviteAll, onChoose)) {
                    (final all?, final choose) => CatchActionRow(
                      primary: CatchDockAction(
                        label: l10n.hostEventReportInviteAll(count: came),
                        loading: inviting,
                        onPressed: all,
                      ),
                      secondary: choose == null
                          ? null
                          : CatchDockAction(
                              label: l10n.hostEventReportChoose,
                              onPressed: choose,
                            ),
                    ),
                    (null, final choose) => CatchButton(
                      label: l10n.hostEventReportChoosePeople,
                      onPressed: choose,
                    ),
                  },
                ],
              ),
            ),
          if (stayInTouch != null)
            CatchSection(
              key: const ValueKey<String>('host-event-report-stay-in-touch'),
              children: [
                CatchFactRow(
                  label: l10n.hostEventReportStayInTouchTitle(
                    count: stayInTouch,
                  ),
                  value: null,
                  support: l10n.hostEventReportStayInTouchBody,
                ),
              ],
            ),
          if (coach != null)
            HostEventCoachSection(brief: coach)
          else if (state.coachWithheld case final withheld?)
            HostEventCoachSection(withheld: withheld),
          if (coach != null && coach.strengths.isNotEmpty)
            CatchSection(
              title: l10n.eventSuccessEventSuccessFeatureBlocksTextWorkingWell,
              children: [
                for (final strength in coach.strengths.take(4))
                  CatchText(strength),
              ],
            ),
          if (coach != null && coach.recommendations.isNotEmpty)
            CatchSection(
              title:
                  l10n.eventSuccessEventSuccessFeatureBlocksTextImproveNextTime,
              children: [
                CatchStepList(
                  key: const ValueKey<String>('host-event-coach-advice'),
                  steps: [
                    for (final advice in coach.recommendations.take(4))
                      CatchStepRowData(
                        title: advice.title,
                        body: advice.rationale,
                      ),
                  ],
                ),
              ],
            ),
          if (state.reviews case final reviews?)
            CatchSection(
              title: l10n.hostEventReportReviewsTitle,
              action: state.reviewCount > reviews.length
                  ? CatchSectionAction.opens(
                      label: l10n.hostEventReportAllReviews(
                        count: state.reviewCount,
                      ),
                      onPressed: onAllReviews,
                    )
                  : null,
              empty: l10n.hostEventReportReviewsEmpty,
              children: [
                for (final review in reviews)
                  HostEventReviewRow(
                    key: ValueKey<String>(
                      'host-event-report-review-${review.id}',
                    ),
                    name: review.reviewerName,
                    rating: review.rating,
                    comment: review.comment,
                    anonymous: review.isAnonymous,
                    onTap: onReview == null ? null : () => onReview!(review),
                  ),
              ],
            ),
          if (state.status == HostEventReportStatus.content) ?photos,
          CatchSection(
            title: l10n.hostEventReportDownloadsTitle,
            children: [
              if (downloadError case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  key: const ValueKey<String>(
                    'host-event-report-download-error',
                  ),
                  context: AppErrorContext.event,
                ),
              for (final (download, file, detail) in downloads.map(
                (download) => switch (download) {
                  HostEventReportDownload.guestList => (
                    download,
                    l10n.hostEventReportDownloadGuestList,
                    l10n.hostEventReportDownloadGuestListDetail,
                  ),
                  HostEventReportDownload.payments => (
                    download,
                    l10n.hostEventReportDownloadPayments,
                    l10n.hostEventReportDownloadPaymentsDetail,
                  ),
                },
              ))
                CatchFactRow(
                  label: file,
                  value: detail,
                  action: CatchRowEndAction(
                    key: ValueKey<String>(
                      'host-event-report-download-${download.name}',
                    ),
                    label: l10n.hostEventReportDownloadAction,
                    semanticLabel: l10n.hostEventReportDownloadActionLabel(
                      file: file,
                    ),
                    busy: downloading.contains(download),
                    onPressed: () => onDownload(download),
                  ),
                ),
            ],
          ),
        ];
      },
    );
  }
}

/// The four stats: Came, Ticket sales, New faces and Rating.
class _HostEventReportStats extends StatelessWidget {
  const _HostEventReportStats({required this.state, required this.showsSales});

  final HostEventReportState state;
  final bool showsSales;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final walkIns = state.walkIns;
    final payments = state.payments;
    final ratingCount = state.ratingCount;
    return CatchMetricSection(
      children: [
        HostAnalyticsMetricTile(
          label: l10n.hostEventReportCame,
          value: state.came,
          note: walkIns == null
              ? null
              : walkIns > 0
              ? l10n.hostEventReportMoreThanBooked(count: walkIns)
              : l10n.hostEventReportOfBooked(booked: state.booked ?? 0),
          noteTone: walkIns != null && walkIns > 0
              ? CatchMetricTileTone.success
              : CatchMetricTileTone.secondary,
        ),
        if (showsSales)
          HostAnalyticsMetricTile(
            label: l10n.hostTodayStatTicketSales,
            value: state.ticketSalesMinor,
            currencyCode: state.currencyCode,
            figure: HostAnalyticsFigure.money,
            note: payments != null && payments > 0
                ? l10n.hostEventReportPayments(count: payments)
                : state.event.isFree
                ? l10n.hostEventReportFree
                : state.ticketSalesMinor == null
                ? l10n.hostEventReportNoFigure
                : null,
          ),
        HostAnalyticsMetricTile(
          label: l10n.hostTodayCountNewFaces,
          value: state.newFaces,
          note: state.newFaces == null ? null : l10n.hostEventReportFirstTime,
        ),
        HostAnalyticsMetricTile(
          label: l10n.hostEventReportRating,
          value: state.rating,
          figure: HostAnalyticsFigure.rating,
          note: ratingCount == null
              ? null
              : ratingCount > 0
              ? l10n.hostEventReportRatedBy(count: ratingCount)
              : l10n.hostEventReportNotRated,
        ),
      ],
    );
  }
}

CatchSurfaceColor _spotlightColor(CatchFormat? format) => switch (format) {
  CatchFormat.run => CatchSurfaceColor.run,
  CatchFormat.dinner => CatchSurfaceColor.dinner,
  CatchFormat.games => CatchSurfaceColor.games,
  CatchFormat.courts => CatchSurfaceColor.courts,
  CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
  null => CatchSurfaceColor.ink,
};
