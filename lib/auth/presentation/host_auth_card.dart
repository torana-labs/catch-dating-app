import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

/// The inset card shared by every Catch Host authentication state.
class HostAuthCard extends StatelessWidget {
  const HostAuthCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The sign-in page sits on the grey ground, so the card floats white
    // above it rather than taking the grey tile it would vanish into.
    return CatchSurface(block: CatchSurfaceBlock.floating, child: child);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CatchText(
          title,
          variant: CatchTextVariant.titleBar,
          tone: CatchTextTone.primary,
        ),
        gapH4,
        CatchText(
          subtitle,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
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
