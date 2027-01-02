part of 'catch_ui_rules.dart';

/// Feedback publication needs resolved symbols, unlike the syntax-only layout
/// rules below: prefixes, typedefs and tear-offs must not bypass the boundary.
class CatchFeedbackRules extends MultiAnalysisRule {
  CatchFeedbackRules()
    : super(
        name: 'catch_feedback_rules',
        description: 'Routes framework feedback through its canonical owner.',
      );

  static const useCanonicalFeedback = LintCode(
    'catch_use_canonical_feedback',
    'Publish transient feedback through CatchNoticeController using showCatchNotice/showCatchNoticeError; keep field errors contextual and persistent statuses in CatchBanner.',
    severity: DiagnosticSeverity.WARNING,
  );
  static const statusStripIsLayoutOwned = LintCode(
    'catch_status_strip_is_layout_owned',
    'Supply CatchBannerStatus through CatchBannerStatusScope; only the top bar, or a screen that has none, draws the line.',
    severity: DiagnosticSeverity.WARNING,
  );
  static const noticeHostIsAppOwned = LintCode(
    'catch_notice_host_is_app_owned',
    'CatchNoticeOverlay belongs once above the router in app.dart; features publish CatchNoticeData rather than creating a route-local overlay.',
    severity: DiagnosticSeverity.WARNING,
  );
  static const notificationDeliveryIsServiceOwned = LintCode(
    'catch_notification_delivery_is_service_owned',
    'FCM foreground delivery belongs to FcmService; features must use the validated session-scoped arrival adapter.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  bool get canUseParsedResult => false;

  @override
  List<DiagnosticCode> get diagnosticCodes => const [
    useCanonicalFeedback,
    statusStripIsLayoutOwned,
    noticeHostIsAppOwned,
    notificationDeliveryIsServiceOwned,
  ];

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final path = context.definingUnit.file.path.replaceAll(r'\', '/');
    if (!path.contains('/lib/') ||
        path.contains('/test/') ||
        path.contains('/integration_test/') ||
        path.contains(_testSupportPackage) ||
        path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart')) {
      return;
    }
    final visitor = _CatchFeedbackVisitor(this, path);
    registry.addInstanceCreationExpression(this, visitor);
    registry.addConstructorReference(this, visitor);
    registry.addMethodInvocation(this, visitor);
    registry.addPrefixedIdentifier(this, visitor);
    registry.addPropertyAccess(this, visitor);
    registry.addNamedType(this, visitor);
    registry.addNamedArgument(this, visitor);
  }
}

class _CatchFeedbackVisitor extends SimpleAstVisitor<void> {
  _CatchFeedbackVisitor(this.rule, this.path);

  final CatchFeedbackRules rule;
  final String path;

  void _check(AstNode node, Element? element) {
    // A doc comment's [reference] resolves to the element it names, but
    // naming a constructor in prose does not call it.
    if (node.thisOrAncestorOfType<Comment>() != null) return;
    final uri = element?.library?.uri.toString();
    if (element is ConstructorElement &&
        element.enclosingElement.name == 'CatchNoticeOverlay' &&
        uri == 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart' &&
        !const {
          '/packages/catch_pages/lib/frame/app_router_root.dart',
          // Widgetbook's notice catalog and the provider-mounted host's page.
          '/widgetbook/lib/primitives/catalog/feedback.dart',
          '/widgetbook/lib/primitives/notice_provider_use_cases.dart',
        }.any(path.endsWith)) {
      rule.reportAtNode(
        node,
        diagnosticCode: CatchFeedbackRules.noticeHostIsAppOwned,
      );
    }
    if (element?.name == 'onMessage' &&
        element?.enclosingElement?.name == 'FirebaseMessaging' &&
        uri == 'package:firebase_messaging/firebase_messaging.dart' &&
        !path.endsWith('/packages/platform/lib/push/fcm_service.dart')) {
      rule.reportAtNode(
        node,
        diagnosticCode: CatchFeedbackRules.notificationDeliveryIsServiceOwned,
      );
    }
    if (element is ConstructorElement &&
        element.enclosingElement.name == 'CatchBanner' &&
        element.name == 'statuses' &&
        uri == 'package:catch_ui/src/components/catch_banner.dart' &&
        !const {
          '/packages/catch_ui/lib/src/components/catch_top_bar.dart',
          '/packages/catch_ui/lib/src/patterns/catch_screen.dart',
          '/widgetbook/lib/primitives/contracts/feedback.dart',
        }.any(path.endsWith)) {
      rule.reportAtNode(
        node,
        diagnosticCode: CatchFeedbackRules.statusStripIsLayoutOwned,
      );
    }
    final constructor =
        element is ConstructorElement &&
            isMaterialLibraryFile(uri, 'snack_bar.dart') &&
            const {
              'SnackBar',
              'SnackBarAction',
            }.contains(element.enclosingElement.name) ||
        element is ConstructorElement &&
            isMaterialLibraryFile(uri, 'snack_bar_theme.dart') &&
            const {
              'SnackBarThemeData',
              'SnackBarTheme',
            }.contains(element.enclosingElement.name) ||
        element is ConstructorElement &&
            isMaterialLibraryFile(uri, 'banner.dart') &&
            element.enclosingElement.name == 'MaterialBanner' ||
        element is ConstructorElement &&
            isMaterialLibraryFile(uri, 'scaffold.dart') &&
            element.enclosingElement.name == 'ScaffoldMessenger';
    final messengerLookup =
        element is MethodElement &&
        element.enclosingElement?.name == 'ScaffoldMessenger' &&
        isMaterialLibraryFile(uri, 'scaffold.dart') &&
        const {'of', 'maybeOf'}.contains(element.name);
    final publisher =
        element is MethodElement &&
        element.enclosingElement?.name == 'ScaffoldMessengerState' &&
        isMaterialLibraryFile(uri, 'scaffold.dart') &&
        const {
          'showSnackBar',
          'showMaterialBanner',
          'clearSnackBars',
          'hideCurrentSnackBar',
          'removeCurrentSnackBar',
          'clearMaterialBanners',
          'hideCurrentMaterialBanner',
          'removeCurrentMaterialBanner',
        }.contains(element.name);
    final messengerType =
        element is InterfaceElement &&
        const {
          'ScaffoldMessenger',
          'ScaffoldMessengerState',
        }.contains(element.name) &&
        isMaterialLibraryFile(uri, 'scaffold.dart');
    final snackbarThemeType =
        element is InterfaceElement &&
        const {'SnackBarThemeData', 'SnackBarTheme'}.contains(element.name) &&
        isMaterialLibraryFile(uri, 'snack_bar_theme.dart');
    final materialAppMessengerKey =
        element is FormalParameterElement &&
        element.name == 'scaffoldMessengerKey' &&
        element.enclosingElement?.name == 'MaterialApp' &&
        isMaterialLibraryFile(uri, 'app.dart');
    if (constructor ||
        messengerLookup ||
        publisher ||
        messengerType ||
        snackbarThemeType ||
        materialAppMessengerKey) {
      rule.reportAtNode(
        node,
        diagnosticCode: CatchFeedbackRules.useCanonicalFeedback,
      );
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) =>
      _check(node, node.constructorName.element);

  @override
  void visitConstructorReference(ConstructorReference node) =>
      _check(node, node.constructorName.element);

  @override
  void visitMethodInvocation(MethodInvocation node) =>
      _check(node.methodName, node.methodName.element);

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) =>
      _check(node, node.element);

  @override
  void visitPropertyAccess(PropertyAccess node) =>
      _check(node, node.propertyName.element);

  @override
  void visitNamedType(NamedType node) => _check(node, node.element);

  @override
  void visitNamedArgument(NamedArgument node) =>
      _check(node, node.correspondingParameter);
}
