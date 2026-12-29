import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _PeopleMenuItem { export }

/// The People view's three-dot menu: what a host does to the whole list now
/// and then, so it stays out of the header.
class HostPeopleMenu extends StatelessWidget {
  const HostPeopleMenu({super.key, required this.onExport});

  /// Saves the people the list shows as a spreadsheet; null while one is
  /// being made.
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchActionMenu<_PeopleMenuItem>(
      tooltip: l10n.hostPeopleMenu,
      variant: CatchIconActionVariant.plain,
      items: [
        CatchActionMenuItem<_PeopleMenuItem>(
          value: _PeopleMenuItem.export,
          label: l10n.hostPeopleExport,
          sublabel: l10n.hostPeopleExportNote,
          icon: CatchIcons.download,
          enabled: onExport != null,
        ),
      ],
      onSelected: (_) => onExport?.call(),
    );
  }
}
