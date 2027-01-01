import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What a map's pin stands for, on a card floating over the map: when it is,
/// its name, a line or two about it, and the buttons that lead on.
///
/// On a phone the card spans the foot of the map. Wider, it keeps a phone's
/// width at the reading side, so the map leads. Both the Explore map and an
/// event's own map show it.
class EventMapCard extends StatelessWidget {
  const EventMapCard({
    super.key,
    required this.title,
    required this.actions,
    this.when,
    this.lines = const [],
    this.failure,
  }) : _loading = false;

  /// The card's own shape while what it stands for is read.
  const EventMapCard.loading({super.key})
    : title = CatchSkeleton.sampleRecordTitle,
      when = null,
      lines = const [CatchSkeleton.sampleTimestampText],
      actions = const [],
      failure = null,
      _loading = true;

  /// When it starts, over the name.
  final String? when;
  final String title;

  /// What else the reader needs to choose: who runs it, where, what it costs.
  /// Blank ones leave no gap.
  final List<String> lines;

  /// Why the last button did not do its work; it stands over them.
  final String? failure;

  /// One or two buttons, the first of them the main one.
  final List<Widget> actions;
  final bool _loading;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final line in lines)
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final about = CatchStack(
      gap: CatchStackGap.g4,
      children: [
        for (final line in shown)
          CatchText(
            line,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
    return Align(
      alignment: AlignmentDirectional.bottomStart,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth:
              CatchWindowSize.fromWidth(
                MediaQuery.sizeOf(context).width,
              ).isCompact
              ? double.infinity
              : CatchLayout.mapCardMaxWidth,
        ),
        child: CatchSheet.contained(
          scrim: false,
          overMap: true,
          kicker: when,
          title: _loading ? null : title,
          footer: _loading
              ? null
              : CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  equal: true,
                  children: actions,
                ),
          // Only what stands on the card shimmers, so the card keeps its own
          // ground over the map.
          child: _loading
              ? CatchSkeleton.content(
                  child: CatchStack(
                    gap: CatchStackGap.g16,
                    children: [
                      CatchText(title, variant: CatchTextVariant.titleBar),
                      about,
                      const CatchButton(
                        label: CatchSkeleton.sampleRecordTitle,
                        fullWidth: true,
                        onPressed: null,
                      ),
                    ],
                  ),
                )
              : CatchStack(
                  children: [
                    about,
                    if (failure case final failure?)
                      CatchNotice.inline(
                        tone: CatchNoticeTone.danger,
                        body: failure,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
