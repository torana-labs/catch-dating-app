import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_id_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Which rows the ID tracker shows.
enum HostProgramIdFilter {
  all,
  toCheck,
  missing,
  passports;

  bool matches(ProgramIdTrackerRow row) => switch (this) {
    all => true,
    toCheck => row.status == ProgramGuestIdStatus.submitted,
    missing => row.status == ProgramGuestIdStatus.missing,
    passports => row.isPassport,
  };
}

/// A decision that was not saved, whose ID it was about, and why.
typedef HostProgramIdNotDecided = ({
  String guestId,
  String name,
  String message,
});

/// IDs for the hotels as a list beside its detail. The list: four numbers that
/// filter it, Send to the hotel and Remind, the hotels and one row per staying
/// guest. The detail: the guest's photos with Accept and Ask for a clearer
/// photo, the masked number, what happened, who has seen it and the privacy
/// note.
class HostProgramIdTrackerBody extends StatelessWidget {
  const HostProgramIdTrackerBody({
    super.key,
    required this.status,
    required this.tracker,
    required this.filter,
    required this.selectedGuestId,
    required this.onBack,
    required this.onHotel,
    required this.onFilter,
    required this.onSelect,
    required this.onDecide,
    required this.onSendToHotels,
    required this.onRemind,
    required this.onRetry,
    this.deciding = const {},
    this.linkFailure,
    this.notDecided = const [],
  });

  final HostProgramStatus status;
  final ProgramIdTracker? tracker;
  final HostProgramIdFilter filter;
  final String? selectedGuestId;
  final VoidCallback onBack;

  /// Null shows every hotel.
  final ValueChanged<String?> onHotel;
  final ValueChanged<HostProgramIdFilter> onFilter;

  /// Opens a guest, or closes the one that is open (null).
  final ValueChanged<ProgramIdTrackerRow?> onSelect;
  final void Function(ProgramIdTrackerRow, ProgramGuestIdDecision) onDecide;

  /// Shares the hotel's handover link; null until one hotel is picked.
  final VoidCallback? onSendToHotels;
  final VoidCallback onRemind;
  final VoidCallback onRetry;

  /// The decisions that are being saved, by guest.
  final Map<String, ProgramGuestIdDecision> deciding;

  /// Why the hotel's link could not be made.
  final String? linkFailure;

  /// Said beside the ID while it is open, and with the name over the guests
  /// once it is not.
  final List<HostProgramIdNotDecided> notDecided;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = status == HostProgramStatus.ready ? this.tracker : null;
    final tracker = ready ?? _sample;
    String nameOf(HostProgramIdFilter filter) => switch (filter) {
      HostProgramIdFilter.all => l10n.hostProgramIdsStaying,
      HostProgramIdFilter.toCheck => l10n.hostProgramIdsToCheck,
      HostProgramIdFilter.missing => l10n.hostProgramIdsMissing,
      HostProgramIdFilter.passports => l10n.hostProgramIdsPassports,
    };
    final selected = tracker.rows
        .where((row) => row.guestId == selectedGuestId)
        .firstOrNull;
    // An ID somebody else decided meanwhile has nothing left to try.
    final decided = {
      for (final row in tracker.rows)
        if (row.status != ProgramGuestIdStatus.submitted) row.guestId,
    };
    final notDecided = [
      for (final left in this.notDecided)
        if (!decided.contains(left.guestId)) left,
    ];
    final list = CatchDataBody<ProgramIdTracker>(
      data: switch (status) {
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        _ when ready != null => CatchData.ready(ready),
        _ => const CatchData.loading(),
      },
      sample: _sample,
      // Back works while the list loads and once it has failed.
      header: CatchPaneHeader(
        title: l10n.hostProgramIdsTitle,
        back: CatchTopBarBack(
          label: l10n.hostProgramBackToProgram,
          onPressed: onBack,
        ),
      ),
      sectionsBuilder: (_) => [
        CatchMetricPicker<HostProgramIdFilter>(
          key: const ValueKey<String>('host-programme-ids-filter'),
          selected: filter,
          label: l10n.hostProgramIdsTitle,
          onChanged: onFilter,
          options: [
            for (final value in HostProgramIdFilter.values)
              CatchOption(
                value: value,
                label: nameOf(value),
                count: switch (value) {
                  HostProgramIdFilter.all => tracker.staying,
                  HostProgramIdFilter.toCheck => tracker.toCheck,
                  HostProgramIdFilter.missing => tracker.missing,
                  HostProgramIdFilter.passports => tracker.passports,
                },
              ),
          ],
        ),
        CatchSection(
          children: [
            if (linkFailure case final message?)
              CatchNotice.inline(tone: CatchNoticeTone.danger, body: message),
            CatchLinkRow(
              key: const ValueKey<String>('host-programme-ids-send'),
              title: l10n.hostProgramIdsSend,
              support: onSendToHotels == null && tracker.hotels.isNotEmpty
                  ? l10n.hostProgramIdsPickHotel
                  : null,
              onTap: onSendToHotels,
            ),
            if (tracker.missing > 0)
              CatchLinkRow(
                key: const ValueKey<String>('host-programme-ids-remind'),
                title: l10n.hostProgramIdsRemind(count: tracker.missing),
                onTap: onRemind,
              ),
          ],
        ),
        CatchStack(
          children: [
            if (tracker.hotels.length > 1)
              CatchRail(
                label: l10n.hostProgramRoomsHotels,
                children: [
                  CatchChip.selectable(
                    label: l10n.hostProgramGuestsAll,
                    selected: tracker.hotelId == null,
                    contractExemption:
                        'A filter of this list; nothing is stored.',
                    onChanged: (_) => onHotel(null),
                  ),
                  for (final hotel in tracker.hotels)
                    CatchChip.selectable(
                      label: hotel.name,
                      count: hotel.staying,
                      selected: hotel.hotelId == tracker.hotelId,
                      contractExemption:
                          'A filter of this list; nothing is stored.',
                      onChanged: (_) => onHotel(hotel.hotelId),
                    ),
                ],
              ),
            CatchSection(
              title: nameOf(filter),
              note: filter == HostProgramIdFilter.all
                  ? l10n.hostProgramIdsInCount(count: tracker.idsIn)
                  : null,
              empty: l10n.hostProgramIdsEmpty,
              children: [
                for (final left in notDecided)
                  if (left.guestId != selected?.guestId)
                    CatchNotice.inline(
                      key: ValueKey<String>(
                        'host-programme-id-failed-${left.guestId}',
                      ),
                      tone: CatchNoticeTone.danger,
                      title: left.name,
                      body: left.message,
                    ),
                for (final row in tracker.rows.where(
                  (row) => ready == null || filter.matches(row),
                ))
                  CatchPersonRow(
                    key: ValueKey<String>('host-programme-id-${row.guestId}'),
                    name: row.displayName,
                    support: [
                      row.hotelName,
                      row.roomLabel,
                    ].whereType<String>().join(' · '),
                    badge: hostProgramIdBadge(l10n, row),
                    selected: row.guestId == selectedGuestId,
                    onTap: () =>
                        onSelect(row.guestId == selectedGuestId ? null : row),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      detailOpen: selected != null,
      children: [
        CatchPane(child: list),
        CatchPane(
          child: ready == null
              ? const SizedBox.shrink()
              : selected == null
              ? CatchPageBody.sections([
                  CatchEmptyState(
                    icon: CatchIcons.protected,
                    title: l10n.hostProgramIdsPick,
                  ),
                ])
              : _HostProgramIdDetail(
                  row: selected,
                  deciding: deciding[selected.guestId],
                  failure: notDecided
                      .where((left) => left.guestId == selected.guestId)
                      .firstOrNull
                      ?.message,
                  onDecide: (decision) => onDecide(selected, decision),
                  onClose: () => onSelect(null),
                ),
        ),
      ],
    );
  }
}

class _HostProgramIdDetail extends StatelessWidget {
  const _HostProgramIdDetail({
    required this.row,
    required this.deciding,
    required this.failure,
    required this.onDecide,
    required this.onClose,
  });

  final ProgramIdTrackerRow row;
  final ProgramGuestIdDecision? deciding;
  final String? failure;
  final ValueChanged<ProgramGuestIdDecision> onDecide;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final images = [row.frontUrl, row.backUrl, row.visaUrl].whereType<String>();
    final sentAt = row.submittedAt;
    return CatchPageBody.sections([
      CatchPaneHeader(
        title: row.displayName,
        back: CatchTopBarBack(
          label: l10n.hostProgramIdsTitle,
          onPressed: onClose,
        ),
      ),
      if (images.isNotEmpty)
        CatchStack.gridLine(
          children: [
            for (final url in images)
              CatchNetworkImage(
                url,
                aspect: 4 / 3,
                corner: CatchNetworkImageSize.md,
                placeholder: CatchNetworkImageColor.tile,
                semanticLabel: l10n.hostProgramIdsImage(name: row.displayName),
              ),
          ],
        ),
      CatchStack(
        children: [
          if (failure case final message?)
            CatchNotice.inline(
              key: const ValueKey<String>('host-programme-id-failed'),
              tone: CatchNoticeTone.danger,
              body: message,
            ),
          if (row.status == ProgramGuestIdStatus.submitted)
            for (final (decision, key, label) in [
              (
                ProgramGuestIdDecision.accept,
                'accept',
                l10n.hostProgramIdsAccept,
              ),
              (
                ProgramGuestIdDecision.askAgain,
                'ask',
                l10n.hostProgramIdsAskAgain,
              ),
            ])
              CatchButton(
                key: ValueKey<String>('host-programme-id-$key'),
                label: label,
                variant: decision == ProgramGuestIdDecision.accept
                    ? CatchButtonVariant.primary
                    : CatchButtonVariant.secondary,
                fullWidth: true,
                status: deciding == decision
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: () => onDecide(decision),
              ),
        ],
      ),
      if (row.hotelName != null || row.idKind != null)
        CatchSection(
          children: [
            if (row.hotelName case final hotel?)
              CatchFactRow(
                label: hotel,
                value: switch (row.roomLabel) {
                  final room? => l10n.hostProgramIdsRoom(room: room),
                  null => null,
                },
              ),
            if (row.idKind case final kind?)
              CatchFactRow(
                label: l10n.hostProgramIdsKindMasked(
                  kind: hostProgramIdKindLabel(l10n, kind),
                ),
                value: l10n.hostProgramIdsMasked(
                  last4: row.numberLast4 ?? '····',
                ),
              ),
          ],
        ),
      CatchSection(
        title: l10n.hostProgramIdsChecks,
        children: [
          CatchTimelineList(
            copy: CatchTimelineListCopy(
              done: l10n.hostRequestsStepDone,
              current: l10n.hostRequestsStepNow,
              next: l10n.hostRequestsStepNext,
            ),
            steps: [
              if (sentAt == null)
                CatchSectionStep(
                  title: l10n.hostProgramIdsNotSent,
                  status: CatchSectionStepStatus.current,
                  tone: CatchSectionStepTone.warning,
                )
              else
                CatchSectionStep(
                  title: l10n.hostProgramIdsSentAt(
                    when: AppTimeFormatters.dateTime(sentAt),
                  ),
                  status: CatchSectionStepStatus.done,
                ),
              if (row.isPassport)
                row.visaUrl == null
                    ? CatchSectionStep(
                        title: l10n.hostProgramIdsNoVisa,
                        status: CatchSectionStepStatus.current,
                        tone: CatchSectionStepTone.warning,
                      )
                    : CatchSectionStep(
                        title: l10n.hostProgramIdsVisaIn,
                        status: CatchSectionStepStatus.done,
                      ),
              if (row.status == ProgramGuestIdStatus.askedAgain)
                CatchSectionStep(
                  title: l10n.hostProgramIdsAskedAgainRow,
                  subtitle: row.askAgainNote,
                  status: CatchSectionStepStatus.current,
                  tone: CatchSectionStepTone.warning,
                ),
              if (row.status == ProgramGuestIdStatus.accepted)
                CatchSectionStep(
                  title: l10n.hostProgramIdsAcceptedRow,
                  status: CatchSectionStepStatus.done,
                ),
            ],
          ),
        ],
      ),
      CatchSection(
        title: l10n.hostProgramIdsSeenBy,
        empty: l10n.hostProgramIdsSeenByEmpty,
        children: [
          for (final view in row.hotelViews.reversed)
            CatchFactRow(
              label: view.hotelName ?? l10n.hostProgramSetupHotel,
              value: [
                l10n.hostProgramIdsFrontDesk,
                AppTimeFormatters.dateTime(view.at),
              ].join(' · '),
            ),
        ],
      ),
      CatchNotice.inline(
        tone: CatchNoticeTone.neutral,
        icon: CatchIcons.protected,
        body: l10n.hostProgramIdsPrivacy,
      ),
    ]);
  }
}

/// A row's ID status as a badge: To check, Accepted, Missing, Asked again
/// or, for a passport still to check, Passport and visa.
CatchIndexRowBadge hostProgramIdBadge(
  AppLocalizations l10n,
  ProgramIdTrackerRow row,
) => switch (row.status) {
  ProgramGuestIdStatus.submitted when row.isPassport => CatchIndexRowBadge(
    label: l10n.hostProgramIdsPassportVisa,
    tone: CatchBadgeTone.info,
  ),
  ProgramGuestIdStatus.submitted => CatchIndexRowBadge(
    label: l10n.hostProgramIdsToCheck,
    tone: CatchBadgeTone.warning,
  ),
  ProgramGuestIdStatus.accepted => CatchIndexRowBadge(
    label: l10n.hostProgramIdsAccepted,
    tone: CatchBadgeTone.success,
  ),
  ProgramGuestIdStatus.missing => CatchIndexRowBadge(
    label: l10n.hostProgramIdsMissing,
  ),
  ProgramGuestIdStatus.askedAgain => CatchIndexRowBadge(
    label: l10n.hostProgramIdsAskedAgain,
  ),
};

String hostProgramIdKindLabel(AppLocalizations l10n, ProgramGuestIdKind kind) =>
    switch (kind) {
      ProgramGuestIdKind.aadhaar => l10n.hostProgramIdsAadhaar,
      ProgramGuestIdKind.passport => l10n.hostProgramIdsPassport,
      ProgramGuestIdKind.licence => l10n.hostProgramIdsLicence,
      ProgramGuestIdKind.voterId => l10n.hostProgramIdsVoterId,
    };

/// The shape of the tracker while it loads, never shown as text.
final _sample = ProgramIdTracker(
  programId: '',
  hotelId: null,
  staying: 200,
  idsIn: 100,
  toCheck: 10,
  missing: 10,
  passports: 10,
  hotels: const [],
  rows: [
    for (var index = 0; index < 5; index++)
      ProgramIdTrackerRow.fromMap({
        'guestId': 'loading-$index',
        'displayName': CatchSkeleton.samplePersonName,
        'hotelName': CatchSkeleton.sampleLocationText,
        'status': ProgramGuestIdStatus.submitted.name,
        'hotelViews': const <Object?>[],
        'revision': 0,
      }),
  ],
);
