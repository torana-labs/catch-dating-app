import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_error_back_button.dart';
import 'package:catch_ui/src/components/catch_error_details_accordion.dart';
import 'package:catch_ui/src/components/catch_error_state.dart';
import 'package:catch_ui/src/foundations/catch_icons.g.dart';
import 'package:catch_ui/src/foundations/catch_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Already-localized recovery and diagnostic labels supplied by the app.
class CatchFrameworkErrorCopy {
  const CatchFrameworkErrorCopy({
    required this.title,
    required this.message,
    required this.debugDetailsLabel,
  });

  final String title;
  final String message;
  final String debugDetailsLabel;
}

/// Placement adapter that mounts [CatchErrorState] as Flutter's
/// [ErrorWidget.builder] fallback.
///
/// The content is the canonical error anatomy. This adapter adds only what a
/// failing tree cannot be trusted to supply: a Material page on the white
/// ground, a safe area, and the Catch theme and a text direction when the
/// failure sits above the app's own. It reads no providers and no router, and
/// it never uses a Scaffold, which cannot lay out in the unbounded slots a
/// failing widget may occupy.
///
/// Its way out is the canonical back action: it pops the nearest navigator
/// that can pop, else the root one, and is left out when neither can. A
/// failure in a tab root keeps the shell around it, so its tabs stay usable.
class CatchFrameworkErrorState extends StatelessWidget {
  const CatchFrameworkErrorState({
    super.key,
    required this.details,
    required this.copy,
    this.showDebugDetails = kDebugMode,
  });

  final FlutterErrorDetails details;
  final CatchFrameworkErrorCopy copy;
  final bool showDebugDetails;

  @override
  Widget build(BuildContext context) {
    Widget page = Builder(
      builder: (context) {
        Widget content = CatchErrorState(
          icon: CatchIcons.error,
          title: copy.title,
          message: copy.message,
          actions: [
            if (_exitNavigator(context) != null)
              CatchErrorBackButton(
                label: _backLabel(context),
                onPressed: () {
                  if (!context.mounted) return;
                  _exitNavigator(context)?.maybePop();
                },
              ),
          ],
          footer: showDebugDetails
              ? CatchErrorDetailsAccordion(
                  details: details.exceptionAsString(),
                  label: copy.debugDetailsLabel,
                )
              : null,
        );
        if (MediaQuery.maybeOf(context) != null) {
          content = SafeArea(child: content);
        }
        return Material(color: CatchTokens.of(context).ground, child: content);
      },
    );
    // The Builder above reads the theme these provide when the failure sits
    // above the app's own.
    if (Theme.of(context).extension<CatchTokens>() == null) {
      page = Theme(data: CatchTheme.light, child: page);
    }
    if (Directionality.maybeOf(context) == null) {
      page = Directionality(textDirection: TextDirection.ltr, child: page);
    }
    return page;
  }
}

/// The nearest navigator that can pop, else the root navigator if it can.
NavigatorState? _exitNavigator(BuildContext context) {
  final nearest = Navigator.maybeOf(context);
  if (nearest != null && nearest.canPop()) return nearest;
  final root = Navigator.maybeOf(context, rootNavigator: true);
  if (root != null && root.canPop()) return root;
  return null;
}

/// Material's localized back label, or its English default when the failure
/// sits above the app's localizations.
String _backLabel(BuildContext context) =>
    (Localizations.of<MaterialLocalizations>(context, MaterialLocalizations) ??
            const DefaultMaterialLocalizations())
        .backButtonTooltip;
