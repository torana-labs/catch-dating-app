import 'dart:async';

import 'package:catch_audience/domain/guest_list_import_preview.dart';
import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/events/roster/host_roster_mapping_field.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/currency_field.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Reads the file again on the server with the host's choices.
typedef GuestListRepreview =
    Future<GuestListImportPreview> Function(
      Map<HostRosterField, int?> mapping,
      GuestListFallbackRevenue? fallbackRevenue,
    );

/// Shows the columns guests.import-list read, lets the host change them and
/// add a fallback ticket price, and returns the preview to review: its rows
/// are already in the host's review session (owner decision on #2061,
/// question 6). The file is read on the server, so columns show what they
/// hold rather than sample values.
Future<GuestListImportPreview?> showHostGuestListColumns(
  BuildContext context, {
  required GuestListImportPreview initial,
  required GuestListRepreview repreview,
  int? suggestedRevenueAmountMinor,
  String defaultRevenueCurrency = defaultCurrencyCode,
}) => showCatchBottomSheet<GuestListImportPreview>(
  context: context,
  builder: (context) => HostGuestListColumnsSheet(
    initial: initial,
    repreview: repreview,
    suggestedRevenueAmountMinor: suggestedRevenueAmountMinor,
    defaultRevenueCurrency: defaultRevenueCurrency,
  ),
);

class HostGuestListColumnsSheet extends StatefulWidget {
  const HostGuestListColumnsSheet({
    super.key,
    required this.initial,
    required this.repreview,
    this.suggestedRevenueAmountMinor,
    this.defaultRevenueCurrency = defaultCurrencyCode,
  });

  final GuestListImportPreview initial;
  final GuestListRepreview repreview;
  final int? suggestedRevenueAmountMinor;
  final String defaultRevenueCurrency;

  @override
  State<HostGuestListColumnsSheet> createState() =>
      _HostGuestListColumnsSheetState();
}

class _HostGuestListColumnsSheetState extends State<HostGuestListColumnsSheet> {
  late GuestListImportPreview _preview = widget.initial;
  late final Map<HostRosterField, int?> _mapping = {...widget.initial.mapping};
  int? _revenueMinor;
  late String _revenueCurrency = widget.defaultRevenueCurrency;
  Timer? _debounce;
  int _generation = 0;
  bool _checking = false;
  Object? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  GuestListFallbackRevenue? get _fallback => switch (_revenueMinor) {
    null => null,
    final amount => (amountMinor: amount, currency: _revenueCurrency),
  };

  /// Asks the server again once the host stops changing choices.
  void _choicesChanged() {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(CatchMotion.searchDebounce, _repreview);
  }

  Future<void> _repreview() async {
    final generation = ++_generation;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final preview = await widget.repreview({..._mapping}, _fallback);
      if (!mounted || generation != _generation) return;
      setState(() => _preview = preview);
    } on Object catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = error);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _checking = false);
      }
    }
  }

  String _shapeHint(
    BuildContext context,
    GuestListColumnShape shape,
  ) => switch (shape) {
    GuestListColumnShape.empty => context.l10n.hostsGuestListColumnShapeEmpty,
    GuestListColumnShape.phoneLike =>
      context.l10n.hostsGuestListColumnShapePhone,
    GuestListColumnShape.emailLike =>
      context.l10n.hostsGuestListColumnShapeEmail,
    GuestListColumnShape.dateLike => context.l10n.hostsGuestListColumnShapeDate,
    GuestListColumnShape.number => context.l10n.hostsGuestListColumnShapeNumber,
    GuestListColumnShape.text => context.l10n.hostsGuestListColumnShapeText,
  };

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    final ready = preview.count('add') + preview.count('update');
    final needsReview =
        preview.count('needsReview') + preview.count('identityConflict');
    final left = preview.count('excluded') + preview.count('skipped');
    final canReview =
        preview.canReview &&
        !_checking &&
        _error == null &&
        _debounce?.isActive != true;
    final hints = [
      for (final shape in preview.columnShapes) _shapeHint(context, shape),
    ];
    return CatchSheet.standard(
      title: context.l10n.hostsOperationalRosterImportTitle,
      subtitle: context.l10n.hostsOperationalRosterImportSubtitle,
      footer: CatchButton.sheet(
        role: CatchButtonEmphasis.commit,
        label: context.l10n.hostsGuestListReviewAction,
        onPressed: canReview ? () => Navigator.of(context).pop(preview) : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CatchNotice.inline(
            title: preview.lines.isEmpty ? null : preview.headline,
            body: preview.lines.isEmpty
                ? preview.headline
                : preview.lines.join('\n'),
          ),
          if (preview.needsMapping) ...[
            gapH8,
            CatchNotice.inline(
              tone: CatchNoticeTone.danger,
              body: context.l10n.hostsGuestListNeedsName,
            ),
          ],
          if (_checking) ...[
            gapH8,
            CatchNotice.inline(
              tone: CatchNoticeTone.neutral,
              body: context.l10n.hostsGuestListChecking,
            ),
          ],
          if (_error != null) ...[
            gapH8,
            CatchNotice.inline(
              tone: CatchNoticeTone.danger,
              body: appErrorMessage(_error!, l10n: context.l10n),
            ),
          ],
          gapH12,
          CatchFieldLanes.divided(
            children: [
              for (final field in HostRosterField.values)
                HostRosterMappingField(
                  field: field,
                  headers: preview.headers,
                  rows: const [],
                  columnHints: hints,
                  value: _mapping[field],
                  onChanged: (value) {
                    _mapping[field] = value;
                    _choicesChanged();
                  },
                ),
            ],
          ),
          gapH12,
          CatchStack(
            children: [
              CatchMoneyField(
                // No contract: the import takes the estimate with its rows.
                key: const ValueKey('host-guest-list-revenue-fallback'),
                label: context.l10n.hostsOperationalRosterRevenueFallbackAmount,
                currency: fieldCurrency(_revenueCurrency),
                amount: _revenueMinor,
                optional: true,
                help: widget.suggestedRevenueAmountMinor == null
                    ? context.l10n.hostsOperationalRosterRevenueFallbackHelp
                    : context.l10n
                          .hostsOperationalRosterRevenueFallbackEventPrice(
                            amount: EventFormatters.priceInPaise(
                              widget.suggestedRevenueAmountMinor!,
                              currencyCode: widget.defaultRevenueCurrency,
                            ),
                          ),
                onChanged: (amount) {
                  _revenueMinor = amount;
                  _choicesChanged();
                },
              ),
              CurrencyField(
                key: const ValueKey('host-guest-list-revenue-currency'),
                label: context.l10n.hostsOperationalRosterFieldCurrency,
                value: _revenueCurrency,
                onChanged: (currency) {
                  _revenueCurrency = currency;
                  _choicesChanged();
                },
              ),
            ],
          ),
          gapH12,
          Wrap(
            spacing: CatchSpacing.s2,
            runSpacing: CatchSpacing.s2,
            children: [
              CatchBadge(
                label: context.l10n.hostsOperationalRosterPreviewCount(
                  count: ready,
                ),
              ),
              CatchBadge(
                label: context.l10n.hostsOperationalRosterNeedsReviewCount(
                  count: needsReview,
                ),
                tone: needsReview == 0
                    ? CatchBadgeTone.neutral
                    : CatchBadgeTone.warning,
              ),
              CatchBadge(
                label: context.l10n.hostsOperationalRosterExcludedCount(
                  count: left,
                ),
              ),
            ],
          ),
          if (preview.sampleNames.isNotEmpty) ...[
            gapH12,
            CatchSection(
              children: [
                for (final name in preview.sampleNames)
                  CatchIndexRow(
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: name,
                    ),
                    title: name,
                    end: const CatchRowEnd.none(),
                    onTap: null,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
