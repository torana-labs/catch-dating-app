import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner.dart';
import 'package:catch_ui/src/components/catch_banner_status_scope.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/primitives/catch_scaled_preferred_size.dart';
import 'package:flutter/material.dart';

/// Safe-area placement owned by CatchScaffold; workspace parents supply insets.
enum CatchScaffoldPlacement { all, top, none }

/// Canonical surface owner for full-screen compositions.
///
/// Named constructors make the route role explicit while this widget keeps
/// background, keyboard resize, and safe-area mechanics out of features.
/// Root-title, primary-rail, and pushed-route shells use [workspace] because their
/// nested owner already applies the appropriate insets.
///
/// It listens to its body's vertical scroll and publishes it to its title and
/// [footer] through [CatchScreenScope], so a dock in the footer paints the
/// ground of the page above it and shows its hairline only while content runs
/// on beneath it, in a pushed route and in a tab shell alike.
class CatchScaffold extends StatefulWidget {
  const CatchScaffold.standalone({
    super.key,
    this.scaffoldKey,
    required this.body,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.safeArea = CatchScaffoldPlacement.all,
    this.extendBody = false,
  }) : title = null,
       footer = null;

  const CatchScaffold.stepFlow({
    super.key,
    this.scaffoldKey,
    required this.body,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.safeArea = CatchScaffoldPlacement.all,
    this.extendBody = false,
  }) : title = null,
       footer = null;

  const CatchScaffold.workspace({
    super.key,
    this.scaffoldKey,
    required this.body,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.title,
    this.footer,
    this.extendBody = false,
  }) : safeArea = CatchScaffoldPlacement.none;

  final Key? scaffoldKey;
  final Widget body;
  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;
  final CatchScaffoldPlacement safeArea;
  final PreferredSizeWidget? title;
  final Widget? footer;
  final bool extendBody;

  @override
  State<CatchScaffold> createState() => _CatchScaffoldState();
}

class _CatchScaffoldState extends State<CatchScaffold> {
  CatchScreenScopeData _data = const CatchScreenScopeData(scrolled: false);

  bool _handleScroll(Notification notification) {
    final data = _data.after(notification, context);
    if (data != null && data != _data) setState(() => _data = data);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final CatchScaffold(
      :scaffoldKey,
      :body,
      :backgroundColor,
      :resizeToAvoidBottomInset,
      :safeArea,
      :title,
      :footer,
      :extendBody,
    ) = widget;
    final statuses = CatchBannerStatusScope.of(context);
    // Keep this ancestry stable when connectivity changes: inserting a new
    // wrapper only while offline would recreate focused editors and state.
    final viewportBody = CatchRowViewport(child: body);
    final content = safeArea == CatchScaffoldPlacement.none
        ? viewportBody
        : CatchBannerStatusScope(
            statuses: const [],
            child: Column(
              children: [
                CatchBanner.statuses(statuses: statuses),
                Expanded(child: viewportBody),
              ],
            ),
          );
    final child = switch (safeArea) {
      CatchScaffoldPlacement.all => SafeArea(child: content),
      CatchScaffoldPlacement.top => SafeArea(bottom: false, child: content),
      CatchScaffoldPlacement.none => content,
    };
    return LayoutBuilder(
      builder: (context, constraints) => CatchScreenScope(
        data: _data,
        child: Scaffold(
          key: scaffoldKey,
          backgroundColor: backgroundColor ?? CatchTokens.of(context).bg,
          resizeToAvoidBottomInset: resizeToAvoidBottomInset,
          extendBody: extendBody,
          appBar: switch (title) {
            final CatchScaledPreferredSize scaled => PreferredSize(
              preferredSize: scaled.preferredSizeFor(
                context,
                width: constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : null,
              ),
              child: scaled,
            ),
            final bar => bar,
          },
          bottomNavigationBar: footer,
          body: NotificationListener<Notification>(
            onNotification: _handleScroll,
            child: child,
          ),
        ),
      ),
    );
  }
}
