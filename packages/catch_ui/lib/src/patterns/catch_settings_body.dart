import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_link_row.dart';
import 'package:catch_ui/src/components/catch_notice.dart';
import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/components/catch_section.dart';
import 'package:catch_ui/src/components/catch_settings_entry.dart';
import 'package:catch_ui/src/patterns/catch_page_body.dart';
import 'package:catch_ui/src/patterns/catch_page_body_size.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// One group of a [CatchSettingsBody]: a title and its settings. A group with
/// no [rows] is not drawn.
@immutable
class CatchSettingsGroup {
  const CatchSettingsGroup({required this.title, required this.rows});

  final String title;

  /// A row that deletes comes last.
  final List<CatchSettingsEntry> rows;
}

/// The way out under the groups of a [CatchSettingsBody]: Sign out,
/// Disconnect. It opens nothing, so it is a button and not a row.
@immutable
class CatchSettingsLeave {
  const CatchSettingsLeave({
    this.buttonKey,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.error,
  });

  final Key? buttonKey;
  final String label;

  /// Null while something is being saved.
  final VoidCallback? onPressed;

  /// It is leaving: the button loads.
  final bool busy;

  /// Why leaving did not go through, over the button.
  final String? error;
}

/// A settings page: groups of rows, then the one button that [leave]s.
///
/// The page owns its layout, so every settings page looks the same. It is one
/// column at the reading width on every window.
class CatchSettingsBody extends StatelessWidget {
  const CatchSettingsBody({
    super.key,
    required this.groups,
    this.header,
    this.leave,
    this.footnote,
  });

  final List<CatchSettingsGroup> groups;

  /// A banner over the groups, such as an account that didn't load.
  final Widget? header;
  final CatchSettingsLeave? leave;

  /// One quiet line at the very end: the app's version.
  final String? footnote;

  static bool _deletes(CatchSettingsEntry row) =>
      row is CatchLinkRow && row.destructive;

  @override
  Widget build(BuildContext context) {
    assert(
      groups.every(
        (group) => group.rows.reversed.skip(1).every((row) => !_deletes(row)),
      ),
      'A row that deletes is the last of its group.',
    );
    final leave = this.leave;
    final footnote = this.footnote;
    return CatchPageBody.sections([
      ?header,
      for (final group in groups)
        if (group.rows.isNotEmpty)
          CatchSection(title: group.title, children: group.rows),
      if (leave != null)
        CatchStack(
          children: [
            if (leave.error case final error?)
              CatchNotice.inline(body: error, tone: CatchNoticeTone.danger),
            CatchButton(
              key: leave.buttonKey,
              label: leave.label,
              variant: CatchButtonVariant.secondary,
              foregroundColor: CatchTokens.of(context).danger,
              fullWidth: true,
              status: leave.busy
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: leave.onPressed,
            ),
          ],
        ),
      if (footnote != null)
        CatchText(
          footnote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.tertiary,
          align: TextAlign.center,
        ),
    ], lane: CatchPageBodySize.reading);
  }
}
