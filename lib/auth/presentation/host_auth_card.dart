import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The inset card shared by every Catch Host authentication state.
class HostAuthCard extends StatelessWidget {
  const HostAuthCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CatchLegacySurface.card(
      borderRole: CatchBorderRole.boundary,
      boxShadow: CatchElevation.none,
      padding: CatchInsets.content,
      child: child,
    );
  }
}

class HostAuthHeader extends StatelessWidget {
  const HostAuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CatchLegacyText(title, variant: CatchLegacyTextVariant.sectionTitle),
        gapH4,
        CatchLegacyText(
          subtitle,
          variant: CatchLegacyTextVariant.supporting,
          color: t.ink2,
        ),
      ],
    );
  }
}

/// A non-interactive primary action surface that preserves the button's
/// geometry while an authentication request is in flight.
class HostAuthProgressButton extends StatelessWidget {
  const HostAuthProgressButton({
    super.key,
    required this.label,
    this.variant = CatchButtonVariant.primary,
  });

  final String label;
  final CatchButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return Semantics(
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: CatchButton(
          label: label,
          leading: SizedBox.square(
            dimension: CatchIconSize.sm,
            child: CatchLoadingIndicator(
              color: variant == CatchButtonVariant.primary
                  ? t.primaryInk
                  : t.ink,
            ),
          ),
          onPressed: null,
          variant: variant,
          isInteractive: false,
          fullWidth: true,
          mode: CatchButtonMode.rounded,
        ),
      ),
    );
  }
}
