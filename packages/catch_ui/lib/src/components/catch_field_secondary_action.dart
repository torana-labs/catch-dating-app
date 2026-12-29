part of 'catch_field.dart';

/// A separate, labelled icon button at the end of a read-only row, such as
/// "Copy" beside a payment reference.
@immutable
final class CatchFieldSecondaryAction {
  const CatchFieldSecondaryAction.command({
    required this.label,
    required this.icon,
    required this.onActivate,
  });

  final String label;
  final IconData icon;
  final VoidCallback onActivate;

  Widget _build(BuildContext context) => CatchIconAction(
    tooltip: label,
    variant: CatchIconActionVariant.plain,
    onPressed: onActivate,
    child: Icon(icon),
  );
}
