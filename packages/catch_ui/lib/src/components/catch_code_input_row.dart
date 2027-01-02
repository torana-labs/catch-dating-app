import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_code_digit_surface.dart';
import 'package:catch_ui/src/primitives/catch_code_input_status.dart';
import 'package:material_ui/material_ui.dart';

/// Token-styled row of verification-code cells.
class CatchCodeInputRow extends StatelessWidget {
  const CatchCodeInputRow({
    super.key,
    this.length = 6,
    this.value = '',
    this.status = CatchCodeInputStatus.ready,
    this.cellKeyPrefix = 'code_digit',
  }) : assert(length > 0);

  final int length;
  final String value;
  final CatchCodeInputStatus status;
  final String cellKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final code = value.length > length ? value.substring(0, length) : value;
    final done = code.length >= length;

    return Row(
      children: [
        for (var i = 0; i < length; i++) ...[
          Expanded(
            child: CatchCodeDigitSurface(
              key: ValueKey('${cellKeyPrefix}_$i'),
              digit: i < code.length ? code[i] : '',
              isActive: !done && i == code.length,
              status: status,
            ),
          ),
          if (i < length - 1) const SizedBox(width: CatchLayout.otpDigitGap),
        ],
      ],
    );
  }
}
