import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One amount on Sales, such as refunds or fees, with a [note] under its name.
class HostSalesLineRow extends StatelessWidget {
  HostSalesLineRow(String id, this.title, this.value, [this.note])
    : super(key: ValueKey<String>('host-sales-$id'));

  final String title;

  /// The amount as it reads.
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: title,
    titleMaxLines: 2,
    subtitle: note,
    end: CatchRowEnd.value(value),
    onTap: null,
  );
}
