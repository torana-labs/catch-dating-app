import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// How many courts there are; it pops the number.
class HostMatchesCourtsSheet extends StatefulWidget {
  const HostMatchesCourtsSheet({super.key});

  /// The most courts an event can have.
  static const int most = 100;

  @override
  State<HostMatchesCourtsSheet> createState() => _HostMatchesCourtsSheetState();
}

class _HostMatchesCourtsSheetState extends State<HostMatchesCourtsSheet> {
  var _courts = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      title: l10n.hostMatchesCourtsTitle,
      footer: CatchButton.sheet(
        role: CatchButtonEmphasis.commit,
        label: l10n.hostMatchesCourtsSave,
        onPressed: () => Navigator.of(context).pop(_courts),
      ),
      child: CatchSection(
        children: [
          CatchIndexRow(
            title: l10n.hostMatchesCourts,
            onTap: null,
            end: CatchRowEnd.control(
              CatchStepper(
                value: _courts,
                min: 1,
                max: HostMatchesCourtsSheet.most,
                decreaseSemanticLabel: l10n.hostRunFewer(
                  setting: l10n.hostMatchesCourts,
                ),
                increaseSemanticLabel: l10n.hostRunMore(
                  setting: l10n.hostMatchesCourts,
                ),
                onChanged: (value) => setState(() => _courts = value.toInt()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
