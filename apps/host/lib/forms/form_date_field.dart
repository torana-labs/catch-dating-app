import 'dart:async';

import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A day the host may set: a tap picks it, the cross takes it out again.
class HostFormDateField extends StatelessWidget with CatchOutlinedField {
  const HostFormDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.placeholder,
  });

  final String label;
  final DateTime? value;

  /// The day as it starts on this phone; null once it is taken out.
  final ValueChanged<DateTime?> onChanged;
  final String? placeholder;

  @override
  Widget build(BuildContext context) => CatchPickerField(
    label: label,
    text: switch (value) {
      null => null,
      final day => AppTimeFormatters.monthDayYear(day.toLocal()),
    },
    placeholder: placeholder,
    icon: CatchIcons.date,
    optional: true,
    onOpen: () => unawaited(_pick(context)),
    onClear: () => onChanged(null),
  );

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final day = value?.toLocal() ?? now;
    final first = DateTime(1900);
    final last = DateTime(now.year + 100, 12, 31);
    final picked = await showCatchDatePicker(
      context: context,
      title: label,
      initialDate: day,
      firstDate: day.isBefore(first) ? day : first,
      lastDate: day.isAfter(last) ? day : last,
    );
    if (picked != null) {
      onChanged(DateTime(picked.year, picked.month, picked.day));
    }
  }
}
