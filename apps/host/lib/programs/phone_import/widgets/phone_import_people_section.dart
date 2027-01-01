import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_person_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The people of a pile at one stage. The first few show; the rest wait
/// behind Show more, so each stage stays in reach on a phone.
class PhoneImportPeopleSection extends StatefulWidget {
  const PhoneImportPeopleSection({
    super.key,
    required this.title,
    required this.entries,
    required this.controller,
    required this.onOpen,
    this.onAdd,
  });

  final String title;
  final List<PhoneImportEntry> entries;

  final PhoneImportController controller;
  final ValueChanged<PhoneImportEntry> onOpen;

  /// Adds one person. Null leaves the way in as the only action.
  final ValueChanged<PhoneImportEntry>? onAdd;

  /// The rows a stage shows at first.
  static const shown = 5;

  @override
  State<PhoneImportPeopleSection> createState() =>
      _PhoneImportPeopleSectionState();
}

class _PhoneImportPeopleSectionState extends State<PhoneImportPeopleSection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entries = widget.entries;
    final hidden = _all ? 0 : entries.length - PhoneImportPeopleSection.shown;
    return CatchSection(
      title: widget.title,
      note: '${entries.length}',
      more: hidden > 0
          ? CatchSectionMore(
              label: l10n.phoneImportShowMore(count: hidden),
              onPressed: () => setState(() => _all = true),
            )
          : null,
      children: [
        for (final entry
            in hidden > 0
                ? entries.take(PhoneImportPeopleSection.shown)
                : entries)
          PhoneImportPersonRow(
            key: ValueKey<String>('phone-import-person-${entry.id}'),
            entry: entry,
            sharedPhone: widget.controller.sharesPhone(entry),
            sending: widget.controller.sending(entry),
            onOpen: () => widget.onOpen(entry),
            onAdd: widget.onAdd == null ? null : () => widget.onAdd!(entry),
          ),
      ],
    );
  }
}
