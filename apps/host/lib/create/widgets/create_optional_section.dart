import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Extra fields a host can leave as they are: one row that says how they
/// stand, and the fields in its place once the host asks for them.
///
/// [open] shows the fields without being asked, when one of them needs an
/// answer or already holds one. Once shown they stay.
class CreateOptionalSection extends StatefulWidget {
  const CreateOptionalSection({
    super.key,
    required this.title,
    required this.summary,
    required this.child,
    this.open = false,
  });

  final String title;
  final String summary;
  final Widget child;
  final bool open;

  @override
  State<CreateOptionalSection> createState() => _CreateOptionalSectionState();
}

class _CreateOptionalSectionState extends State<CreateOptionalSection> {
  late bool _open = widget.open;

  @override
  void didUpdateWidget(CreateOptionalSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _open = _open || widget.open;
  }

  @override
  Widget build(BuildContext context) {
    if (_open) return widget.child;
    void show() => setState(() => _open = true);
    return CatchSection(
      container: CatchSectionVariant.menu,
      children: [
        CatchIndexRow(
          title: widget.title,
          body: widget.summary,
          onTap: show,
          end: CatchRowEnd.action(
            label: context.l10n.hostCreateChange,
            semanticLabel: context.l10n.hostCreateChangeGroup(
              group: widget.title,
            ),
            onPressed: show,
          ),
        ),
      ],
    );
  }
}
