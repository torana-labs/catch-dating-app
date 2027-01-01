import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Asks why, sends the report with [onSend] and says whether it went through.
Future<bool> showPersonReportSheet(
  BuildContext context, {
  required String name,
  String? title,
  String? body,
  required Future<void> Function(PersonReportReason reason) onSend,
}) async =>
    await showCatchBottomSheet<bool>(
      context: context,
      builder: (_) => PersonReportSheet(
        name: name,
        title: title,
        body: body,
        onSend: onSend,
      ),
    ) ??
    false;

/// The one sheet that reports a person, wherever it is opened from.
///
/// Picking a reason sends nothing: an urgent report can stop the other
/// person's messages, so it goes out on its own button. A report that fails
/// says so here and keeps the reason picked.
class PersonReportSheet extends StatefulWidget {
  const PersonReportSheet({
    super.key,
    required this.name,
    this.title,
    this.body,
    required this.onSend,
  });

  /// The send button, for tests.
  static const sendKey = ValueKey<String>('person_report_sheet.send');

  final String name;

  /// Own words when what is reported is one message of [name].
  final String? title;
  final String? body;
  final Future<void> Function(PersonReportReason reason) onSend;

  @override
  State<PersonReportSheet> createState() => _PersonReportSheetState();
}

class _PersonReportSheetState extends State<PersonReportSheet> {
  PersonReportReason? _reason;
  bool _sending = false;
  Object? _error;

  Future<void> _send(PersonReportReason reason) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_PersonReportSheetState._send:await:widget.onSend watch CAT156 -- The opener's controller owns the report; this sheet only holds its busy flag and its failure while it is open, and closes once the report went through.
      await widget.onSend(reason);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = error;
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reason = _reason;
    final error = _error;
    return PopScope(
      canPop: !_sending,
      child: CatchSheet.sections(
        [
          for (final (title, threatensSafety) in [
            (l10n.personReportSafetyTitle, true),
            (l10n.personReportBehaviorTitle, false),
          ])
            CatchSection(
              title: title,
              children: [
                for (final option in PersonReportReason.values)
                  if (option.threatensSafety == threatensSafety)
                    CatchMenuRow<PersonReportReason>.sheet(
                      key: ValueKey<PersonReportReason>(option),
                      item: CatchMenuItem<PersonReportReason>(
                        value: option,
                        label: personReportReasonLabel(l10n, option),
                        selected: option == reason,
                        variant: CatchMenuItemVariant.choice,
                      ),
                      onSelected: (picked, _) {
                        if (picked != reason) catchSelectionHaptic();
                        setState(() => _reason = picked);
                      },
                    ),
              ],
            ),
        ],
        title: widget.title ?? l10n.personReportTitle(name: widget.name),
        subtitle: widget.body ?? l10n.personReportBody(name: widget.name),
        primary: CatchDockAction(
          key: PersonReportSheet.sendKey,
          label: l10n.personReportSend,
          loading: _sending,
          onPressed: reason == null ? null : () => unawaited(_send(reason)),
        ),
        error: error == null
            ? null
            : appErrorMessage(writeFailure(error), l10n: l10n),
      ),
    );
  }
}

String personReportReasonLabel(
  AppLocalizations l10n,
  PersonReportReason reason,
) => switch (reason) {
  PersonReportReason.assault => l10n.personReportAssault,
  PersonReportReason.stalking => l10n.personReportStalking,
  PersonReportReason.threats => l10n.personReportThreats,
  PersonReportReason.intimateImages => l10n.personReportIntimateImages,
  PersonReportReason.minor => l10n.personReportMinor,
  PersonReportReason.fraud => l10n.personReportFraud,
  PersonReportReason.harassment => l10n.personReportHarassment,
  PersonReportReason.unwantedContact => l10n.personReportUnwantedContact,
  PersonReportReason.hate => l10n.personReportHate,
  PersonReportReason.fakeProfile => l10n.personReportFakeProfile,
  PersonReportReason.inappropriateContent => l10n.personReportInappropriate,
  PersonReportReason.spam => l10n.personReportSpam,
  PersonReportReason.other => l10n.personReportOther,
};
