import 'package:catch_connections/domain/cross_paths_suggestion.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_explore_card.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

// A draft for a choice, never merged: a person in Explore as one piece.
// a: one print. b: a print in the event's color. c: words on the photo.
// d: a print beside its words. e: the photo over the event's color.
const personDraft = 'a';

class PersonPrintDraft extends StatelessWidget {
  const PersonPrintDraft({
    super.key,
    required this.suggestion,
    required this.event,
  });

  static const width = 260.0;

  final CrossPathsSuggestion suggestion;
  final Event event;

  @override
  Widget build(BuildContext context) {
    final profile = suggestion.profile;
    final name = '${crossPathsFirstName(profile.name)}, ${profile.age}';
    final plan = 'Going to ${event.title}';
    final time = context.l10n.crossPathsExploreCardEventDateTime(
      date: EventFormatters.shortDate(event.startTime),
      time: EventFormatters.time(event.startTime),
    );
    final photo = CatchNetworkImage(profile.primaryPhotoThumbnailUrl ?? '');
    final format = catchFormatForActivity(event.activityKind);

    Widget words({Color? ink, Color? soft}) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: CatchTextVariant.displaySm
              .style(CatchWindowSize.compact)
              .copyWith(color: ink),
        ),
        const SizedBox(height: CatchSpacing.s1),
        // Room for two lines, so pieces side by side end together.
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: personDraft == 'd'
                ? 0
                : MediaQuery.textScalerOf(context).scale(44),
          ),
          child: Text(
            plan,
            maxLines: MediaQuery.textScalerOf(context).scale(1) > 1.4
                ? null
                : 2,
            overflow: MediaQuery.textScalerOf(context).scale(1) > 1.4
                ? null
                : TextOverflow.ellipsis,
            style: CatchTextVariant.body
                .style(CatchWindowSize.compact)
                .copyWith(color: ink),
          ),
        ),
        const SizedBox(height: CatchSpacing.micro2),
        Text(
          time,
          style: CatchTextVariant.bodySmall
              .style(CatchWindowSize.compact)
              .copyWith(color: soft ?? ink),
        ),
      ],
    );

    Widget print({
      required Color paper,
      required Color ink,
      Color? soft,
      bool shadow = false,
    }) => DecoratedBox(
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(CatchRadius.sm),
        boxShadow: shadow
            ? CatchElevation.float(Theme.of(context).brightness)
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(CatchRadius.xs),
              child: AspectRatio(aspectRatio: 4 / 5, child: photo),
            ),
            const SizedBox(height: CatchSpacing.s3),
            words(ink: ink, soft: soft),
          ],
        ),
      ),
    );

    final day = CatchTokens.light;
    final tokens = CatchTokens.of(context);
    return Semantics(
      button: true,
      label: '$name. $plan. $time',
      excludeSemantics: true,
      child: switch (personDraft) {
        'a' => print(
          paper: Colors.white,
          ink: day.ink,
          soft: day.ink2,
          shadow: true,
        ),
        'b' => print(paper: format.accent, ink: format.ink),
        'c' => ClipRRect(
          borderRadius: BorderRadius.circular(CatchRadius.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: width * 5 / 4),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Positioned.fill(child: photo),
                // Full strength from the first word down.
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 96),
                  padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.34, 1],
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0.6),
                        Colors.black.withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                  child: words(ink: Colors.white),
                ),
              ],
            ),
          ),
        ),
        'd' => CatchSurface(
          padding: CatchSurfacePadding.sm,
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(CatchRadius.sm),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(width: 92, height: 115, child: photo),
                  ),
                ),
              ),
              const SizedBox(width: CatchSpacing.s4),
              Expanded(
                child: words(ink: tokens.ink, soft: tokens.ink2),
              ),
            ],
          ),
        ),
        _ => ClipRRect(
          borderRadius: BorderRadius.circular(CatchRadius.lg),
          child: ColoredBox(
            color: format.accent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(aspectRatio: 1, child: photo),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: words(ink: format.ink),
                ),
              ],
            ),
          ),
        ),
      },
    );
  }
}
