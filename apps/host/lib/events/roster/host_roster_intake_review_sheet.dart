import 'package:catch_audience/data/host_roster_intake_repository.dart';
import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_host_app/events/roster/host_roster_import_copy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

Future<HostRosterIntakeReview?> showHostRosterIntakeReview(
  BuildContext context, {
  required HostRosterIntakeReview review,
  required ValueListenable<int> scopeRevision,
  required Future<HostRosterIntakeReview> Function(
    HostRosterIntakeReview review,
    Iterable<String> rowIds,
  )
  onSetExcluded,
  required Future<HostRosterIntakeReview> Function(
    HostRosterIntakeReview review,
  )
  onApply,
}) => showCatchBottomSheet<HostRosterIntakeReview>(
  context: context,
  builder: (context) => HostRosterIntakeReviewSheet(
    review: review,
    scopeRevision: scopeRevision,
    onSetExcluded: onSetExcluded,
    onApply: onApply,
  ),
);

class HostRosterIntakeReviewSheet extends StatefulWidget {
  const HostRosterIntakeReviewSheet({
    super.key,
    required this.review,
    required this.scopeRevision,
    required this.onSetExcluded,
    required this.onApply,
  });

  final HostRosterIntakeReview review;
  final ValueListenable<int> scopeRevision;
  final Future<HostRosterIntakeReview> Function(
    HostRosterIntakeReview review,
    Iterable<String> rowIds,
  )
  onSetExcluded;
  final Future<HostRosterIntakeReview> Function(HostRosterIntakeReview review)
  onApply;

  @override
  State<HostRosterIntakeReviewSheet> createState() =>
      _HostRosterIntakeReviewSheetState();
}

class _HostRosterIntakeReviewSheetState
    extends State<HostRosterIntakeReviewSheet> {
  late HostRosterIntakeReview _review = widget.review;
  late final int _initialScopeRevision;
  var _pending = false;
  var _scopeInvalidated = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _initialScopeRevision = widget.scopeRevision.value;
    widget.scopeRevision.addListener(_handleScopeChange);
  }

  @override
  void dispose() {
    widget.scopeRevision.removeListener(_handleScopeChange);
    super.dispose();
  }

  void _handleScopeChange() {
    if (_scopeInvalidated ||
        widget.scopeRevision.value == _initialScopeRevision) {
      return;
    }
    setState(() => _scopeInvalidated = true);
    Navigator.of(context).maybePop();
  }

  Future<void> _excludeUnresolved() async {
    final ids = _review.unresolvedRowIds.toList(growable: false);
    if (_pending || ids.isEmpty) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostRosterIntakeReviewSheetState._excludeUnresolved:await:widget.onSetExcluded watch CAT156 -- Existing bounded review signal at _HostRosterIntakeReviewSheetState._excludeUnresolved (await:widget.onSetExcluded). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final review = await widget.onSetExcluded(_review, {
        ..._review.excludedRowIds,
        ...ids,
      });
      if (mounted && !_scopeInvalidated) setState(() => _review = review);
    } catch (error) {
      if (mounted && !_scopeInvalidated) setState(() => _error = error);
    } finally {
      if (mounted && !_scopeInvalidated) setState(() => _pending = false);
    }
  }

  Future<void> _restoreExcluded() async {
    if (_pending || _review.excludedRowIds.isEmpty) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostRosterIntakeReviewSheetState._restoreExcluded:await:widget.onSetExcluded watch CAT156 -- Existing bounded review signal at _HostRosterIntakeReviewSheetState._restoreExcluded (await:widget.onSetExcluded). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final review = await widget.onSetExcluded(_review, const []);
      if (mounted && !_scopeInvalidated) setState(() => _review = review);
    } catch (error) {
      if (mounted && !_scopeInvalidated) setState(() => _error = error);
    } finally {
      if (mounted && !_scopeInvalidated) setState(() => _pending = false);
    }
  }

  Future<void> _apply() async {
    if (_pending || !_review.eligibleForApply) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostRosterIntakeReviewSheetState._apply:await:widget.onApply watch CAT156 -- Existing bounded review signal at _HostRosterIntakeReviewSheetState._apply (await:widget.onApply). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final applied = await widget.onApply(_review);
      if (mounted && !_scopeInvalidated) Navigator.of(context).pop(applied);
    } catch (error) {
      if (mounted && !_scopeInvalidated) setState(() => _error = error);
    } finally {
      if (mounted && !_scopeInvalidated) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_scopeInvalidated) return const SizedBox.shrink();
    final unresolved = _review.unresolvedRowIds.length;
    return CatchSheet.sections(
      [
        Semantics(
          liveRegion: true,
          child: Wrap(
            spacing: CatchSpacing.s2,
            runSpacing: CatchSpacing.s2,
            children: [
              for (final (label, count, tone) in [
                for (final kind in const [
                  'add',
                  'update',
                  'unchanged',
                  'excluded',
                ])
                  (
                    _kindLabel(context, kind),
                    _review.counts[kind] ?? 0,
                    CatchBadgeTone.neutral,
                  ),
                (
                  _kindLabel(context, 'needsReview'),
                  (_review.counts['needsReview'] ?? 0) +
                      (_review.counts['identityConflict'] ?? 0),
                  CatchBadgeTone.warning,
                ),
              ])
                if (count > 0)
                  CatchBadge(
                    label: context.l10n.hostsOperationalRosterIntakeCount(
                      kind: label,
                      count: count,
                    ),
                    tone: tone,
                  ),
            ],
          ),
        ),
        if (unresolved > 0)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: context.l10n.hostsOperationalRosterIntakeExceptions(
              count: unresolved,
            ),
            actions: [
              CatchNoticeAction(
                key: const ValueKey('host-roster-intake-exclude'),
                label: context.l10n.hostsOperationalRosterIntakeExclude(
                  count: unresolved,
                ),
                onPressed: _excludeUnresolved,
              ),
              CatchNoticeAction(
                key: const ValueKey('host-roster-intake-correct'),
                label: context.l10n.hostsOperationalRosterIntakeCorrectMapping,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        if (_review.excludedRowIds.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CatchButton(
              key: const ValueKey('host-roster-intake-restore'),
              label: context.l10n.hostsOperationalRosterIntakeRestore(
                count: _review.excludedRowIds.length,
              ),
              onPressed: _restoreExcluded,
              variant: CatchButtonVariant.quiet,
            ),
          ),
        CatchFieldLanes.divided(
          children: [
            for (final row in _review.rows)
              CatchField.read(
                copy: catchFieldCopy(context.l10n),
                title: row.displayName.trim().isEmpty
                    ? context.l10n.hostsOperationalRosterIntakeRow(
                        row: row.sourceRowNumber,
                      )
                    : context.l10n.hostsOperationalRosterIntakeRowIdentity(
                        name: row.displayName,
                        row: row.sourceRowNumber,
                      ),
                body: _rowBody(context, row),
                bodyMaxLines: 14,
              ),
          ],
        ),
      ],
      title: context.l10n.hostsOperationalRosterIntakeReviewTitle,
      subtitle: context.l10n.hostsOperationalRosterIntakeReviewSubtitle(
        fileName: _review.fileName,
      ),
      primary: CatchDockAction(
        key: const ValueKey('host-roster-intake-apply'),
        label: context.l10n.hostsOperationalRosterIntakeApply,
        onPressed: _review.eligibleForApply ? _apply : null,
        loading: _pending,
      ),
      error: _error == null
          ? null
          : context.l10n.hostsOperationalRosterIntakeRetry,
    );
  }
}

String _kindLabel(BuildContext context, String kind) => switch (kind) {
  'add' => context.l10n.hostsOperationalRosterIntakeKindAdd,
  'update' => context.l10n.hostsOperationalRosterIntakeKindUpdate,
  'unchanged' => context.l10n.hostsOperationalRosterIntakeKindUnchanged,
  'excluded' => context.l10n.hostsOperationalRosterIntakeKindExcluded,
  _ => context.l10n.hostsOperationalRosterIntakeKindNeedsReview,
};

String _rowBody(BuildContext context, HostRosterIntakePreviewRow row) {
  final changes = {for (final change in row.fieldChanges) change.field: change};
  final reference = row.externalReference;
  return [
    if (row.issueCode case final issue?)
      _issueCopy(context, issue)
    else
      _kindLabel(context, row.kind),
    if (reference != null && !changes.containsKey('externalReference'))
      context.l10n.hostsOperationalRosterIntakeReference(reference: reference),
    for (final change in row.fieldChanges)
      // The row's title already has a new guest's name, and the amount already
      // has its currency.
      if (!(change.field == 'displayName' && change.currentValue == null) &&
          !(change.field == 'revenueCurrency' &&
              changes.containsKey('revenueAmountMinor')))
        _changeCopy(context, change, changes['revenueCurrency']),
  ].join('\n');
}

/// One value the file brings, as a person reads it, with what it was.
String _changeCopy(
  BuildContext context,
  HostRosterIntakeFieldChange change,
  HostRosterIntakeFieldChange? currency,
) {
  final l10n = context.l10n;
  final field = _fieldCopy(context, change.field);
  final before = _valueCopy(
    context,
    change.field,
    change.currentValue,
    currency?.currentValue,
  );
  final after = _valueCopy(
    context,
    change.field,
    change.proposedValue,
    currency?.proposedValue,
  );
  final line = before == null
      ? l10n.hostsOperationalRosterIntakeFieldNew(
          field: field,
          after: after ?? '',
        )
      : after == null
      ? l10n.hostsOperationalRosterIntakeFieldRemoved(
          field: field,
          before: before,
        )
      : l10n.hostsOperationalRosterIntakeFieldChange(
          field: field,
          before: before,
          after: after,
        );
  final note = switch (change.origin) {
    'hostCorrection' => l10n.hostsOperationalRosterIntakeOriginHostCorrection,
    'modelProposal' => l10n.hostsOperationalRosterIntakeOriginModelProposal,
    _ => null,
  };
  return note == null ? line : '$line · $note';
}

/// A stored value in a person's words: never a code or an amount in paise.
String? _valueCopy(
  BuildContext context,
  String field,
  String? value,
  String? currency,
) {
  if (value == null) return null;
  final l10n = context.l10n;
  return switch (field) {
    'revenueAmountMinor' => switch (int.tryParse(value)) {
      null => value,
      // The file may change only the figure; then we don't know its currency.
      final minor when currency == null => minorCurrencyAmountInputText(minor),
      final minor => formatMinorCurrency(minor, currencyCode: currency),
    },
    'cityMarketId' => cityLabel(value),
    'revenueSource' => switch (value) {
      'hostImport' => l10n.hostsOperationalRosterIntakeAmountFromFile,
      'providerOrder' => l10n.hostsOperationalRosterIntakeAmountBookingSite,
      _ => l10n.hostsOperationalRosterIntakeAmountEstimate,
    },
    'status' => switch (value) {
      'registered' => l10n.hostEventsGuestsBooked,
      'waitlisted' => l10n.hostEventsGuestsWaitlist,
      'checkedIn' => l10n.doorMeterLabel,
      'cancelled' => l10n.hostEventsGuestsCancelled,
      'invited' => l10n.hostProgramTeamInvitedBadge,
      _ => value,
    },
    _ => value,
  };
}

String _fieldCopy(BuildContext context, String field) => switch (field) {
  'displayName' => hostRosterFieldCopy(context, HostRosterField.displayName),
  'phone' => hostRosterFieldCopy(context, HostRosterField.phone),
  'email' => hostRosterFieldCopy(context, HostRosterField.email),
  'cityMarketId' => hostRosterFieldCopy(context, HostRosterField.city),
  'externalReference' => hostRosterFieldCopy(
    context,
    HostRosterField.externalReference,
  ),
  'arrivalGroup' => hostRosterFieldCopy(context, HostRosterField.arrivalGroup),
  'ticketType' => hostRosterFieldCopy(context, HostRosterField.ticketType),
  'revenueAmountMinor' => hostRosterFieldCopy(
    context,
    HostRosterField.revenueAmount,
  ),
  'revenueCurrency' => hostRosterFieldCopy(
    context,
    HostRosterField.revenueCurrency,
  ),
  'revenueSource' => context.l10n.hostsOperationalRosterIntakeRevenueSource,
  'status' => hostRosterFieldCopy(context, HostRosterField.status),
  _ => field,
};

String _issueCopy(BuildContext context, String code) => switch (code) {
  'missing-name' || 'missing-name-column' || 'duplicate-mapped-column' =>
    context.l10n.hostsOperationalRosterIntakeIssueName,
  'missing-stable-identity' ||
  'email-only-identity' ||
  'duplicate-row' ||
  'duplicate-identity' =>
    context.l10n.hostsOperationalRosterIntakeIssueTicketIdentity,
  'invalid-phone' ||
  'shared-phone-identity' ||
  'contact-belongs-to-another-attendee' =>
    context.l10n.hostsOperationalRosterIntakeIssuePhoneIdentity,
  'invalid-email' => context.l10n.hostsOperationalRosterIntakeIssueEmail,
  'invalid-city' => context.l10n.hostsOperationalRosterIntakeIssueCity,
  'invalid-revenue-amount' || 'missing-revenue-currency' =>
    context.l10n.hostsOperationalRosterIntakeIssueRevenue,
  'unknown-status' ||
  'excluded-status' ||
  'cancelled-status-needs-explicit-review' =>
    context.l10n.hostsOperationalRosterIntakeIssueStatus,
  'catch-booking-authority' =>
    context.l10n.hostsOperationalRosterIntakeIssueCatchBooking,
  'claimed-identity' =>
    context.l10n.hostsOperationalRosterIntakeIssueClaimedIdentity,
  _ => context.l10n.hostsOperationalRosterIntakeIssueGeneric,
};
