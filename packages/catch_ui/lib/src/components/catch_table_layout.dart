// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_step_rows_layout.dart';
import 'package:catch_ui/src/components/catch_table.dart';
import 'package:catch_ui/src/components/catch_table_fit.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The labels over the divided rows of a [CatchTable], in the columns of [fit].
class CatchTableLayout extends StatelessWidget {
  const CatchTableLayout({
    super.key,
    required this.fit,
    required this.children,
  });

  final CatchTableFit fit;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CatchTableScope(
      columns: fit.columns,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: CatchSpacing.micro10),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: fit.labelScale,
              child: Row(
                children: [
                  for (final (index, column) in fit.columns.indexed) ...[
                    if (index > 0) const SizedBox(width: CatchSpacing.s2),
                    Expanded(
                      flex: column.flex,
                      child: CatchText(
                        column.label,
                        variant: CatchTextVariant.labelKicker,
                        tone: CatchTextTone.secondary,
                        align: column.placement == CatchTablePlacement.end
                            ? TextAlign.right
                            : null,
                        maxLines: 1,
                        fitWords: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          CatchStepRowsLayout(children: children),
        ],
      ),
    );
  }
}
