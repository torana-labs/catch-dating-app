import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class EmptyHeroCard extends StatelessWidget {
  const EmptyHeroCard({super.key, this.fullBleed = false, this.onFindEvent});

  final bool fullBleed;
  final VoidCallback? onFindEvent;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final content = EmptyHeroBody(
      onFindEvent: onFindEvent ?? () => context.go(Routes.exploreScreen.path),
      showWelcomeEyebrow: fullBleed,
    );

    if (fullBleed) {
      return CatchLegacySurface(
        width: double.infinity,
        height: CatchLayout.dashboardEmptyHeroHeight,
        radius: 0,
        gradient: t.heroGrad,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
            const Positioned.fill(child: CustomPaint(painter: _HeroLineWash())),
            Padding(
              padding: CatchInsets.pageBody.copyWith(
                top: CatchSpacing.s12,
                bottom: CatchSpacing.s5,
              ),
              child: content,
            ),
          ],
        ),
      );
    }

    return CatchLegacySurface(
      padding: CatchInsets.contentRelaxed,
      radius: CatchRadius.heroCard,
      gradient: t.heroGrad,
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

class EmptyHeroBody extends StatelessWidget {
  const EmptyHeroBody({
    super.key,
    required this.onFindEvent,
    this.showWelcomeEyebrow = false,
  });

  final VoidCallback onFindEvent;
  final bool showWelcomeEyebrow;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showWelcomeEyebrow) ...[
          CatchKickerText(
            label: context.l10n.dashboardEmptyHeroCardTextWelcomeToCatch,
            color: CatchTokens.editorialWhite,
            maxLines: null,
          ),
          gapH28,
        ],
        CatchKickerText(
          label: context.l10n.dashboardEmptyHeroCardTextNoEventsBooked,
          color: CatchTokens.editorialWhite,
          maxLines: null,
        ),
        gapH10,
        CatchLegacyText(
          context.l10n.dashboardEmptyHeroCardTextYourCatchesUnlockAfter,
          variant: CatchLegacyTextVariant.headline,
          color: CatchTokens.editorialWhite,
        ),
        gapH8,
        CatchLegacyText(
          context.l10n.dashboardEmptyHeroCardTextTheDatingAppWhere,
          variant: CatchLegacyTextVariant.supporting,
          color: CatchTokens.editorialWhite,
        ),
        gapH16,
        Semantics(
          hint:
              context.l10n.dashboardEmptyHeroCardVisiblecopyOpensTheExplorePage,
          child: CatchButton(
            label: context.l10n.dashboardEmptyHeroCardLabelFindAnEventNear,
            onPressed: onFindEvent,
            variant: CatchButtonVariant.light,
            fullWidth: true,
          ),
        ),
      ],
    );
  }
}

// ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
class _HeroLineWash extends CustomPainter {
  const _HeroLineWash();

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = CatchTokens.editorialWhite.withValues(
        alpha: CatchOpacity.editorialGridLine,
      )
      ..strokeWidth = CatchStroke.hairline;
    for (var x = -size.height; x < size.width + size.height; x += 22) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroLineWash oldDelegate) => false;
}
