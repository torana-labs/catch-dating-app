import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_baseline_overhang_layout.dart';
import 'package:catch_ui/src/components/catch_section_action.dart';
import 'package:catch_ui/src/components/catch_section_header.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet's title, the sentence under it and an [action] at the title's end.
///
/// The link sits on the title's line without making it taller, so the sheet
/// doesn't move when one such as "Reset all" comes and goes.
class CatchSheetHeader extends StatelessWidget {
  const CatchSheetHeader({super.key, this.title, this.subtitle, this.action});

  final String? title;
  final String? subtitle;
  final CatchSectionAction? action;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    final subtitle = this.subtitle;
    return CatchOverhangStack(
      direction: Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: CatchSpacing.micro2,
      children: [
        if (title != null && title.isNotEmpty)
          CatchSectionHeader(
            title,
            variant: CatchTextVariant.titleBar,
            action: action,
          ),
        // The link's tap area reaches over the sentence.
        if (subtitle != null && subtitle.isNotEmpty)
          IgnorePointer(
            child: CatchText(
              subtitle,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ),
      ],
    );
  }
}
