import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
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

/// IDs for the hotels (RbProgIdTracker) as a list beside its detail. The
/// list: the pane header with Send to the hotels, four numbers, Remind,
/// the hotels, the filters and one row per staying guest. The detail: the
/// guest with Accept and Ask for a clearer photo, the masked number, the
/// checks, who has seen it and the privacy note.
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
    this.failed = const {},
  });

  final HostProgramStatus status;
  final ProgramIdTracker? tracker;
  final HostProgramIdFilter filter;
  final String? selectedGuestId;
  final VoidCallback onBack;

  /// Null shows every hotel.
  final ValueChanged<String?> onHotel;
  final ValueChanged<HostProgramIdFilter> onFilter;
  final ValueChanged<ProgramIdTrackerRow> onSelect;
  final void Function(ProgramIdTrackerRow, ProgramGuestIdDecision) onDecide;

  /// Shares the hotel's handover link; null without a hotel to send to.
  final VoidCallback? onSendToHotels;
  final VoidCallback onRemind;
  final VoidCallback onRetry;

  /// The decision on its way for each guest, by their ID.
  final Map<String, ProgramGuestIdDecision> deciding;

  /// The names of the guests whose last decision wasn't saved, by their ID.
  final Map<String, String> failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tracker = this.tracker;
    if (status != HostProgramStatus.ready || tracker == null) {
      return HostProgramStateBody.pane(
        title: l10n.hostProgramIdsTitle,
        status: status,
        onBack: onBack,
        onRetry: onRetry,
      );
    }
    final rows = tracker.rows.where(filter.matches).toList();
    final selected = tracker.rows
        .where((row) => row.guestId == selectedGuestId)
        .firstOrNull;
    final filters = [
      (HostProgramIdFilter.all, l10n.hostProgramGuestsAll, null),
      (
        HostProgramIdFilter.toCheck,
        l10n.hostProgramIdsToCheck,
        tracker.toCheck,
      ),
      (
        HostProgramIdFilter.missing,
        l10n.hostProgramIdsMissing,
        tracker.missing,
      ),
      (
        HostProgramIdFilter.passports,
        l10n.hostProgramIdsPassports,
        tracker.passports,
      ),
    ];
    final list = CatchPane(
      child: CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchPaneHeader(
              title: l10n.hostProgramIdsTitle,
              back: CatchTopBarBack(
                label: l10n.hostProgramBackToProgram,
                onPressed: onBack,
              ),
            ),
            // The guest who is open says it above their own two buttons.
            for (final MapEntry(key: guestId, value: name) in failed.entries)
              if (guestId != selected?.guestId)
                CatchNotice.inline(
                  key: ValueKey<String>('host-programme-id-failed-$guestId'),
                  tone: CatchNoticeTone.danger,
                  title: name,
                  body: l10n.hostProgramIdsDecisionFailed,
                ),
            CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              minShare: 96,
              children: [
                CatchMetricTile.stat(
                  label: l10n.hostProgramIdsStaying,
                  value: '${tracker.staying}',
                ),
                CatchMetricTile.stat(
                  label: l10n.hostProgramIdsIn,
                  value: '${tracker.idsIn}',
                ),
                CatchMetricTile.stat(
                  label: l10n.hostProgramIdsToCheck,
                  value: '${tracker.toCheck}',
                ),
                CatchMetricTile.stat(
                  label: l10n.hostProgramIdsMissing,
                  value: '${tracker.missing}',
                ),
              ],
            ),
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchButton(
                  key: const ValueKey<String>('host-programme-ids-send'),
                  label: l10n.hostProgramIdsSend,
                  fullWidth: true,
                  onPressed: onSendToHotels,
                ),
                if (tracker.missing > 0)
                  CatchButton(
                    key: const ValueKey<String>('host-programme-ids-remind'),
                    label: l10n.hostProgramIdsRemind(count: tracker.missing),
                    variant: CatchButtonVariant.secondary,
                    fullWidth: true,
                    onPressed: onRemind,
                  ),
              ],
            ),
            if (tracker.hotels.length > 1)
              CatchPageTabBar<String>.segmented(
                selected: tracker.hotelId ?? '',
                label: l10n.hostProgramRoomsHotels,
                size: CatchPageTabBarSize.sm,
                onChanged: (id) => onHotel(id.isEmpty ? null : id),
                options: [
                  CatchOption<String>(
                    value: '',
                    label: l10n.hostProgramGuestsAll,
                  ),
                  for (final hotel in tracker.hotels)
                    CatchOption<String>(
                      value: hotel.hotelId,
                      label: l10n.hostProgramIdsHotelCount(
                        name: hotel.name,
                        count: hotel.staying,
                      ),
                    ),
                ],
              ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g6,
              wrap: true,
              children: [
                for (final (value, label, count) in filters)
                  CatchChip.choice(
                    key: ValueKey<String>('host-programme-ids-${value.name}'),
                    label: label,
                    count: count,
                    selected: filter == value,
                    mode: CatchChipMode.single,
                    size: CatchChipSize.sm,
                    onPressed: () => onFilter(value),
                  ),
              ],
            ),
            CatchSection(
              empty: l10n.hostProgramIdsEmpty,
              children: [
                for (final row in rows)
                  CatchIndexRow(
                    key: ValueKey<String>('host-programme-id-${row.guestId}'),
                    title: row.displayName,
                    subtitle: [
                      row.hotelName,
                      row.roomLabel,
                    ].whereType<String>().join(' · '),
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.sm,
                      name: row.displayName,
                    ),
                    badge: hostProgramIdBadge(l10n, row),
                    selected: row.guestId == selectedGuestId,
                    onTap: () => onSelect(row),
                    end: const CatchRowEnd.opens(),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    final detail = CatchPane(
      child: CatchPageBody(
        child: selected == null
            ? CatchEmptyState(
                icon: CatchIcons.protected,
                title: l10n.hostProgramIdsPick,
              )
            : _HostProgramIdDetail(
                row: selected,
                deciding: deciding[selected.guestId],
                failed: failed.containsKey(selected.guestId),
                onDecide: onDecide,
                onClose: () => onSelect(selected),
              ),
      ),
    );
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      detailOpen: selected != null,
      children: [list, detail],
    );
  }
}

class _HostProgramIdDetail extends StatelessWidget {
  const _HostProgramIdDetail({
    required this.row,
    required this.deciding,
    required this.failed,
    required this.onDecide,
    required this.onClose,
  });

  final ProgramIdTrackerRow row;
  final ProgramGuestIdDecision? deciding;
  final bool failed;
  final void Function(ProgramIdTrackerRow, ProgramGuestIdDecision) onDecide;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final images = [row.frontUrl, row.backUrl, row.visaUrl].whereType<String>();
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchPaneHeader(
          title: row.displayName,
          kicker: row.hotelName,
          back: CatchTopBarBack(
            label: l10n.hostProgramIdsTitle,
            onPressed: onClose,
          ),
        ),
        CatchIndexRow(
          title: row.displayName,
          subtitle: row.roomLabel == null
              ? null
              : l10n.hostProgramIdsRoom(room: row.roomLabel!),
          leading: CatchAvatar.system(
            size: CatchAvatarSize.lg,
            name: row.displayName,
          ),
          badge: hostProgramIdBadge(l10n, row),
          onTap: null,
          end: const CatchRowEnd.none(),
        ),
        if (row.idKind != null)
          CatchSurface(
            child: CatchStack(
              gap: CatchStackGap.g4,
              children: [
                CatchText(
                  l10n.hostProgramIdsKindMasked(
                    kind: hostProgramIdKindLabel(l10n, row.idKind!),
                  ),
                  variant: CatchTextVariant.labelCode,
                ),
                CatchText(
                  l10n.hostProgramIdsMasked(last4: row.numberLast4 ?? '····'),
                  variant: CatchTextVariant.displaySm,
                ),
              ],
            ),
          ),
        if (images.isNotEmpty)
          CatchStack.gridLine(
            gap: CatchStackGap.g8,
            children: [
              for (final url in images)
                CatchNetworkImage(
                  url,
                  aspect: 4 / 3,
                  corner: CatchNetworkImageSize.md,
                  placeholder: CatchNetworkImageColor.tile,
                  semanticLabel: l10n.hostProgramIdsImage(
                    name: row.displayName,
                  ),
                ),
            ],
          ),
        if (failed || row.status == ProgramGuestIdStatus.submitted)
          CatchStack(
            gap: CatchStackGap.g12,
            align: CatchStackAlign.stretch,
            children: [
              if (failed)
                CatchNotice.inline(
                  key: const ValueKey<String>('host-programme-id-failed'),
                  tone: CatchNoticeTone.danger,
                  body: l10n.hostProgramIdsDecisionFailed,
                ),
              if (row.status == ProgramGuestIdStatus.submitted)
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  wrap: true,
                  children: [
                    for (final (decision, key, label) in [
                      (
                        ProgramGuestIdDecision.accept,
                        'host-programme-id-accept',
                        l10n.hostProgramIdsAccept,
                      ),
                      (
                        ProgramGuestIdDecision.askAgain,
                        'host-programme-id-ask',
                        l10n.hostProgramIdsAskAgain,
                      ),
                    ])
                      CatchButton(
                        key: ValueKey<String>(key),
                        label: label,
                        variant: decision == ProgramGuestIdDecision.accept
                            ? CatchButtonVariant.primary
                            : CatchButtonVariant.secondary,
                        status: deciding == decision
                            ? CatchButtonStatus.loading
                            : CatchButtonStatus.idle,
                        onPressed: () => onDecide(row, decision),
                      ),
                  ],
                ),
            ],
          ),
        CatchSection(
          title: l10n.hostProgramIdsChecks,
          children: [
            CatchIndexRow(
              title: row.submittedAt == null
                  ? l10n.hostProgramIdsNotSent
                  : l10n.hostProgramIdsSentAt(
                      when: AppTimeFormatters.dateTime(row.submittedAt!),
                    ),
              marker: row.submittedAt == null
                  ? CatchIndexRowTone.warning
                  : CatchIndexRowTone.success,
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
            if (row.status == ProgramGuestIdStatus.askedAgain)
              CatchIndexRow(
                title: l10n.hostProgramIdsAskedAgainRow,
                subtitle: row.askAgainNote,
                marker: CatchIndexRowTone.warning,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
            if (row.status == ProgramGuestIdStatus.accepted)
              CatchIndexRow(
                title: l10n.hostProgramIdsAcceptedRow,
                marker: CatchIndexRowTone.success,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
            if (row.isPassport)
              CatchIndexRow(
                title: row.visaUrl == null
                    ? l10n.hostProgramIdsNoVisa
                    : l10n.hostProgramIdsVisaIn,
                marker: row.visaUrl == null
                    ? CatchIndexRowTone.warning
                    : CatchIndexRowTone.success,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramIdsSeenBy,
          empty: l10n.hostProgramIdsSeenByEmpty,
          children: [
            for (final view in row.hotelViews.reversed)
              CatchIndexRow(
                title: view.hotelName ?? l10n.hostProgramSetupHotel,
                subtitle: l10n.hostProgramIdsFrontDesk,
                end: CatchRowEnd.value(AppTimeFormatters.dateTime(view.at)),
                onTap: null,
              ),
          ],
        ),
        CatchNotice.inline(
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.protected,
          body: l10n.hostProgramIdsPrivacy,
        ),
      ],
    );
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
