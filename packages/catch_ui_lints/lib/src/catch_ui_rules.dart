// size-exemption: pre-existing; split before it grows further.
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'catch_drawing_migration.dart';
import 'catch_ui_rules_tables.g.dart';
import 'flutter_libraries.dart';
import 'migration_scope.dart';
import 'source_roots.dart';

part 'catch_new_root_rules.dart';
part 'catch_ui_test_rules.dart';
part 'catch_ui_mutation_rules.dart';
part 'catch_ui_feedback_rules.dart';
part 'catch_ui_text_rules.dart';
part 'catch_ui_owner_paths.dart';

// The Event Detail page: its screen, body and state files, and the dock.
const _eventDetailPathFragments = <String>[
  '/packages/catch_pages/lib/event/event_detail_',
  '/packages/catch_pages/lib/event/widgets/event_detail_',
];

// Shared test support (pump helpers, golden support, design fixtures) is test
// code although it sits in a package's lib/: the root, app and Widgetbook
// suites import it.
const _testSupportPackage = '/packages/catch_test_support/';

// Bottom-bar slots, their hosts, and what a bar in them must not be: the
// dock owns the fill, the hairline and the home-indicator inset.
const _bottomBarSlotHosts = <String>{
  'AdaptiveTabScaffold',
  'CatchScreen',
  'Scaffold',
};
const _bottomBarSlots = <String>[
  'anchoredFallback',
  'bottomNavigationBar',
  'dock',
  'footer',
];
const _bottomBarClassSuffixes = <String>[
  'ActionBar',
  'BottomBar',
  'BottomNavigationBar',
  'CtaBar',
  'Dock',
];
const _bottomBarPaintingTypes = <String>{
  'ColoredBox',
  'Container',
  'DecoratedBox',
  'Material',
  'SafeArea',
};

const _excludedPathFragments = <String>[
  '/packages/catch_tokens/lib/',
  '/packages/platform/lib/theme/',
  '/packages/platform/lib/schema_contracts/generated/',
  '/packages/l10n/lib/generated/',
];

// These exact L1 definitions replace the former core/theme owners.
// Neighboring foundation files remain checked like any other shared source.
const _foundationDefinitionPaths = <String>{
  '/packages/catch_ui/lib/src/foundations/catch_fonts.dart',
  '/packages/catch_ui/lib/src/foundations/catch_text_styles.dart',
  '/packages/catch_ui/lib/src/foundations/catch_icons.dart',
  '/packages/catch_ui/lib/src/foundations/catch_theme.dart',
};

const _spacingNamedArguments = <String>{
  'height',
  'width',
  'top',
  'right',
  'bottom',
  'left',
  'horizontal',
  'vertical',
  'all',
  'mainAxisSpacing',
  'crossAxisSpacing',
  'runSpacing',
  'spacing',
  'contentPadding',
};

const _surfaceShellConstructors = <String>{
  'AnimatedContainer',
  'Container',
  'DecoratedBox',
};

final _allowDebtPattern = RegExp(
  r'(?:alpha|breakpoint|color-sweep|control|icon-size|motion|radius|shadow|sizing|spacing|surface|token|typography|ui-system):allow:|ignore(?:_for_file)?:[^\n]*\bcatch_(?!arch_|ui_lints/catch_arch_|no_raw_surface_shell|ui_lints/catch_no_raw_surface_shell)[a-z0-9_]+',
);

const _localDesignConstantWords = <String>{
  'alpha',
  'color',
  'duration',
  'elevation',
  'extent',
  'gap',
  'height',
  'inset',
  'margin',
  'offset',
  'opacity',
  'padding',
  'radius',
  'shadow',
  'size',
  'width',
};

const _tokenPrefixes = <String>{
  'CatchFormWorkspaceTokens',
  'CatchWelcomeTokens',
  'CatchIconSize',
  'CatchLayout',
  'CatchGaps',
  'CatchInsets',
  'CatchElevation',
  'CatchBorder',
  'CatchOpacity',
  'CatchMotion',
  'CatchAspectRatio',
  'CatchRadius',
  'CatchSpacing',
  'CatchStroke',
};

const _tokenSourceNames = <String>{
  ..._tokenPrefixes,
  'ActivityPalette',
  'CatchFonts',
  'CatchTextStyles',
  'CatchTokens',
  'Sizes',
};

const _assetPathConstructors = <String>{'AssetImage', 'ExactAssetImage'};

const _platformPackages = <String>{
  'connectivity_plus',
  'firebase_messaging',
  'image_picker',
  'share_plus',
  'url_launcher',
};

const _manualAsyncSnapshotMembers = <String>{
  'asData',
  'hasError',
  'hasValue',
  'isLoading',
  'valueOrNull',
};

const _lowLevelTypographyRoles = <String>{'bodyS', 'bodyM', 'titleS'};

final _legacySpacingNamePattern = RegExp(
  r'^p(?:2|3|4|6|8|10|12|14|16|18|20|24|32|40|48|64)$',
);

final _screenGutterNamePattern = RegExp(
  r'(?:Body|Page|Screen)[A-Za-z0-9_]*Padding$',
);

const _roundedAffordanceConstructors = <String>{
  'CatchBadge',
  'CatchButton',
  'CatchChip',
  'CatchIconAction',
  'CatchPersonAvatar',
  'CatchPersonAvatarStack',
  'CatchSearchField',
  'CatchSkeleton',
  'CatchToggleInput',
};

const _roundedAffordanceNameFragments = <String>{
  'Avatar',
  'Badge',
  'Button',
  'Chip',
  'IconTile',
  'Image',
  'PageDots',
  'Pill',
  'Progress',
  'Sash',
  'SearchField',
  'Segmented',
  'Skeleton',
  'Slider',
  'StatusDot',
  'Switch',
  'Thumbnail',
  'Toggle',
};

const catchUiLintFontFamilies = <String>{
  'Archivo',
  'Roboto',
  'CupertinoSystemText',
  'CupertinoSystemDisplay',
  '.AppleSystemUIFont',
  'Segoe UI',
  'IBM Plex Mono',
};

const _hairlineLiteralLimit = 1.0;

class CatchUiLayoutRules extends MultiAnalysisRule {
  CatchUiLayoutRules()
    : super(
        name: 'catch_ui_layout_rules',
        description: 'Enforces Catch semantic UI layout invariants.',
      );

  static const rawUiSpacing = LintCode(
    'catch_no_raw_ui_spacing',
    'Use a named CatchSpacing/CatchLayout token or CatchSectionList gap instead of a raw UI spacing number.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const useSectionList = LintCode(
    'catch_use_section_list',
    'Use CatchSectionList or its named placement recipes for adjacent semantic sections instead of manually interleaving spacers.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noTokenArithmetic = LintCode(
    'catch_no_token_arithmetic',
    'Move token arithmetic into a named CatchLayout/CatchSpacing helper so layout intent is reusable and reviewable.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const preferSemanticInsets = LintCode(
    'catch_prefer_semantic_insets',
    'Use CatchInsets, a named inset contract, or a layout primitive instead of composing feature padding inline from CatchSpacing.',
    severity: DiagnosticSeverity.INFO,
  );

  static const eventDetailPrefersPhotoThumbnail = LintCode(
    'catch_event_detail_prefers_photo_thumbnail',
    'Event detail visuals must use EventThumbnail so photos lead when available and activity artwork is only the fallback.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawMaterialControl = LintCode(
    'catch_no_raw_material_control',
    'Use {0} instead of this raw Material/Cupertino control in audited feature UI.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawButtonControl = LintCode(
    'catch_no_raw_button_control',
    'Use a Catch control primitive or add the missing primitive instead of this raw Material/Cupertino input control.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawColor = LintCode(
    'catch_no_raw_color',
    'Use CatchTokens, ActivityPalette, or a named color role instead of a raw Color/Colors/CupertinoColors value.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawTextStyle = LintCode(
    'catch_no_raw_text_style',
    'Use CatchTextStyles instead of constructing a raw TextStyle in app UI.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawFontDrift = LintCode(
    'catch_no_raw_font_drift',
    'Use CatchTextStyles instead of raw GoogleFonts or fontFamily strings.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noDirectFontBuilder = LintCode(
    'catch_no_direct_font_builder',
    'Use a semantic CatchTextStyles role instead of calling CatchFonts directly in app UI.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawLetterSpacing = LintCode(
    'catch_no_raw_letter_spacing',
    'Define letter spacing in CatchTextStyles instead of overriding it at a call site.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawRadius = LintCode(
    'catch_no_raw_radius',
    'Use CatchRadius tokens instead of raw Radius/BorderRadius numeric values.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawContentDimension = LintCode(
    'catch_no_raw_content_dimension',
    'Use flexible constraints, aspect ratios, CatchLayout, or a named dimension contract instead of a raw fixed content dimension.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noLocalDesignConstant = LintCode(
    'catch_no_local_design_constant',
    'Route private feature UI constants through Catch tokens or a shared primitive instead of owning raw design values locally.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawIconSource = LintCode(
    'catch_no_raw_icon_source',
    'Use CatchIcons or a semantic icon contract instead of referencing Icons directly in app UI.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawIconSize = LintCode(
    'catch_no_raw_icon_size',
    'Use CatchIconSize size tokens or a primitive-owned semantic icon size instead of a raw icon size.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawAlpha = LintCode(
    'catch_no_raw_alpha',
    'Use CatchOpacity or a named opacity contract instead of a raw alpha/opacity value.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawShadow = LintCode(
    'catch_no_raw_shadow',
    'Use CatchElevation/CatchSurface elevation roles or a named component shadow contract instead of raw shadow/elevation values.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawMotion = LintCode(
    'catch_no_raw_motion',
    'Use CatchMotion or a named motion helper instead of raw Duration/Curves values in app UI.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawBreakpoint = LintCode(
    'catch_no_raw_breakpoint',
    'Use CatchLayout breakpoints or a named responsive contract instead of hardcoded width checks.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawSurfaceShell = LintCode(
    'catch_no_raw_surface_shell',
    'Drawing belongs in catch_ui. Arrange existing Catch components instead of adding an SDK drawing constructor or subclass, or reading a Theme.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawStrokeWidth = LintCode(
    'catch_no_raw_stroke_width',
    'Use CatchBorder semantic roles, CatchStroke, or a primitive-owned stroke contract instead of a raw stroke width.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawAssetPath = LintCode(
    'catch_no_raw_asset_path',
    'Route asset paths through a named asset contract instead of passing raw assets/... strings to image loaders.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noNestedRoundedRectangles = LintCode(
    'catch_no_nested_rounded_rectangles',
    'Avoid nesting rounded rectangle surfaces. Use a divided section, hairline delimiter, or flattened layout inside the rounded container.',
    severity: DiagnosticSeverity.INFO,
  );

  static const iconButtonRequiresTooltip = LintCode(
    'catch_icon_button_requires_tooltip',
    'Icon-only buttons need a tooltip or an enclosing semantic label.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noAllowDebt = LintCode(
    'catch_no_allow_debt',
    'Remove temporary Catch UI allow debt or replace it with a narrow source-of-truth exception.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noWidgetReturningMethod = LintCode(
    'catch_no_widget_returning_method',
    'Extract private Widget-returning helpers in feature presentation code to named Widget classes.',
    severity: DiagnosticSeverity.INFO,
  );

  static const useNamedCatchFieldConstructor = LintCode(
    'catch_use_named_catch_field_constructor',
    'Use a named CatchField constructor so field anatomy is selected by contract.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const useNamedCatchSectionConstructor = LintCode(
    'catch_use_named_catch_section_constructor',
    'Use a named CatchSection constructor so section anatomy is selected by contract.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const mutationPendingRequiresError = LintCode(
    'catch_mutation_pending_requires_error',
    'Mutation "{0}" is used for isPending without hasError or a Catch mutation error surface.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noRawNetworkImage = LintCode(
    'catch_no_raw_network_image',
    'Use CatchNetworkImage instead of Image.network so caching, decode sizing, loading, and error behavior stay consistent.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noPresentationPlatformImport = LintCode(
    'catch_no_presentation_platform_import',
    'Move platform-plugin access behind a controller, provider, service, or repository seam.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noTokensPropDrilling = LintCode(
    'catch_no_tokens_prop_drilling',
    'Read CatchTokens at the rendering boundary instead of passing CatchTokens through widget constructors.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noPresentationRepositoryReach = LintCode(
    'catch_no_presentation_repository_reach',
    'Read feature state through a controller/view-model provider instead of reaching from a widget into a repository provider.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noLegacySpacingToken = LintCode(
    'catch_no_legacy_spacing_token',
    'Use CatchSpacing, CatchGaps, or a semantic CatchInsets/CatchLayout role instead of legacy Sizes.p* tokens.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noLowLevelTypographyRole = LintCode(
    'catch_no_low_level_typography_role',
    'Use a semantic CatchTextStyles role owned by the surface instead of a low-level bodyS/bodyM/titleS role.',
    severity: DiagnosticSeverity.INFO,
  );

  static const screenGutterUsesSemanticInsets = LintCode(
    'catch_screen_gutter_uses_semantic_insets',
    'Use CatchInsets.pageBody* or a screen layout primitive instead of rebuilding a page gutter from CatchSpacing.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const textRequiresStyle = LintCode(
    'catch_text_requires_style',
    '{0}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noBrittlePumpTiming = LintCode(
    'catch_no_brittle_pump_timing',
    'Use deterministic pump helpers instead of pumpAndSettle, fixed-duration pumps, or warnIfMissed: false.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noPositionalWidgetFinder = LintCode(
    'catch_no_positional_widget_finder',
    'Use a semantic key or uniquely-scoped finder instead of .at/.first/.last positional selection.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noAsyncFlushHack = LintCode(
    'catch_no_async_flush_hack',
    'Use the deterministic async flush helper instead of Future<void>.delayed(Duration.zero).',
    severity: DiagnosticSeverity.WARNING,
  );

  static const shellOwnsTabScaffold = LintCode(
    'catch_shell_owns_tab_scaffold',
    'Only consumer_tab_layout.dart may instantiate the root tab scaffold or a Scaffold with bottom navigation; the Host shell composes CatchAppShell.',
    severity: DiagnosticSeverity.INFO,
  );

  static const dockOwnsBottomBar = LintCode(
    'catch_dock_owns_bottom_bar',
    'A bottom bar is a CatchDock, which paints the page ground through the home indicator and draws its hairline only over scrolled content. Pass CatchDock or CatchDock.custom to the footer, dock or bottomNavigationBar slot; do not paint a fill or wrap the bar in its own SafeArea.',
    severity: DiagnosticSeverity.INFO,
  );

  static const fieldRequiresSectionContext = LintCode(
    'catch_field_requires_section_context',
    'Place CatchField inside CatchSection, fieldRows or CatchFieldLanes.',
    severity: DiagnosticSeverity.INFO,
  );

  static const fieldGeometryIsSectionOwned = LintCode(
    'catch_field_geometry_is_section_owned',
    'Field paint scopes and focus surfaces are design-system internals. Choose a CatchSection/CatchFieldLanes variant or a responsive interaction policy.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const fieldDividerIsSectionOwned = LintCode(
    'catch_field_divider_is_section_owned',
    'Sibling dividers and lane gutters belong to CatchSection or CatchFieldLanes, not an individual field or feature override.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const sectionListRequiresEmptyPolicy = LintCode(
    'catch_section_list_requires_empty_policy',
    'CatchSectionList must declare emptyBuilder or the explicit emptyStateOmitted opt-out.',
    severity: DiagnosticSeverity.INFO,
  );

  static const asyncRequiresStateSurface = LintCode(
    'catch_async_requires_state_surface',
    'Convert watched AsyncValue snapshots with catchAsyncStateFromAsyncValue or render them exhaustively through CatchAsyncBoundary; do not inspect raw snapshot flags or force value/requireValue.',
    severity: DiagnosticSeverity.INFO,
  );

  static const asyncRequiresRetry = LintCode(
    'catch_async_requires_retry',
    'CatchAsyncBoundary and its sliver constructor must declare onRetry so both provider errors and initial-load timeouts have an actionable recovery path.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const errorStateRequiresAction = LintCode(
    'catch_error_state_requires_action',
    'Full-screen and sliver Catch error states must declare onRetry or nonempty actions so the user always has a recovery or exit path.',
    severity: DiagnosticSeverity.WARNING,
  );

  static const noRawErrorSurface = LintCode(
    'catch_no_raw_error_surface',
    'Use CatchErrorState with an appropriate mode, or CatchSliverErrorState, instead of a raw Center(Text(...)) failure surface.',
    severity: DiagnosticSeverity.INFO,
  );

  static const noShellLocalMeasurement = LintCode(
    'catch_no_shell_local_measurement',
    'Use CatchLayout roles or shell-provided layout context instead of feature-local MediaQuery size or LayoutBuilder decisions.',
    severity: DiagnosticSeverity.INFO,
  );

  @override
  bool get canUseParsedResult => true;

  @override
  List<DiagnosticCode> get diagnosticCodes => const [
    rawUiSpacing,
    useSectionList,
    noTokenArithmetic,
    preferSemanticInsets,
    eventDetailPrefersPhotoThumbnail,
    noRawMaterialControl,
    noRawButtonControl,
    noRawColor,
    noRawTextStyle,
    noRawFontDrift,
    noDirectFontBuilder,
    noRawLetterSpacing,
    noRawRadius,
    noRawContentDimension,
    noLocalDesignConstant,
    noRawIconSource,
    noRawIconSize,
    noRawAlpha,
    noRawShadow,
    noRawMotion,
    noRawBreakpoint,
    noRawSurfaceShell,
    noRawStrokeWidth,
    noRawAssetPath,
    noNestedRoundedRectangles,
    iconButtonRequiresTooltip,
    noAllowDebt,
    noWidgetReturningMethod,
    useNamedCatchFieldConstructor,
    useNamedCatchSectionConstructor,
    mutationPendingRequiresError,
    noRawNetworkImage,
    noPresentationPlatformImport,
    noTokensPropDrilling,
    noPresentationRepositoryReach,
    noLegacySpacingToken,
    noLowLevelTypographyRole,
    screenGutterUsesSemanticInsets,
    textRequiresStyle,
    noBrittlePumpTiming,
    noPositionalWidgetFinder,
    noAsyncFlushHack,
    shellOwnsTabScaffold,
    dockOwnsBottomBar,
    fieldRequiresSectionContext,
    fieldGeometryIsSectionOwned,
    fieldDividerIsSectionOwned,
    sectionListRequiresEmptyPolicy,
    asyncRequiresStateSurface,
    asyncRequiresRetry,
    errorStateRequiresAction,
    noRawErrorSurface,
    noShellLocalMeasurement,
  ];

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final path = _normalizedPath(context);
    if (_isGeneratedCatchUiSource(path, context.definingUnit.content)) return;
    if (_isTestPath(path)) {
      registry.addCompilationUnit(
        this,
        _CatchUiTestVisitor(this, ruleContext: context),
      );
      return;
    }
    if (!_isAppPath(path)) return;

    final isZeroDrawingPath = newRootSourcePath(path);
    final visitor = _CatchUiLayoutVisitor(
      this,
      ruleContext: context,
      path: path,
      isEventDetailPath: _isEventDetailPath(path),
      isColorExemptPath: false,
      // Every screen rule holds under the D24 roots, whatever the folder is
      // named.
      isFeaturePresentationPath:
          isZeroDrawingPath || _isFeaturePresentationPath(path),
      isPresentationPath: isZeroDrawingPath || _isPresentationPath(path),
      isSizingScannerPath: _isSizingScannerPath(path),
      isUiSystemScannerPath: isZeroDrawingPath || _isUiSystemScannerPath(path),
      isZeroDrawingPath: isZeroDrawingPath,
    );
    registry.addInstanceCreationExpression(this, visitor);
    registry.addNamedArgument(this, visitor);
    registry.addBinaryExpression(this, visitor);
    registry.addMethodDeclaration(this, visitor);
    registry.addFunctionDeclaration(this, visitor);
    registry.addMethodInvocation(this, visitor);
    registry.addFunctionExpressionInvocation(this, visitor);
    registry.addPrefixedIdentifier(this, visitor);
    registry.addPropertyAccess(this, visitor);
    registry.addSimpleStringLiteral(this, visitor);
    registry.addImportDirective(this, visitor);
    registry.addCompilationUnit(this, visitor);
    registry.addVariableDeclaration(this, visitor);
  }

  String _normalizedPath(RuleContext context) {
    return context.definingUnit.file.path.replaceAll(r'\', '/');
  }

  // A Catch UI generator's output, such as the launch reel's outlines, is
  // data; its source of truth is the generator, which the rules cannot see.
  // Only the named outputs qualify, and only while they keep the header, so a
  // header alone exempts nothing.
  bool _isGeneratedCatchUiSource(String path, String source) {
    if (!_generatedCatchUiSourcePaths.any(path.endsWith)) return false;
    final header = source.split('\n').first;
    return RegExp(r'^// (?:GENERATED|Generated by)\b').hasMatch(header) &&
        RegExp('do not edit', caseSensitive: false).hasMatch(header);
  }

  bool _isAppPath(String path) {
    return path.contains('/lib/') &&
        !_excludedPathFragments.any(path.contains) &&
        !_foundationDefinitionPaths.any(path.endsWith) &&
        !path.endsWith('.g.dart') &&
        !path.endsWith('.freezed.dart');
  }

  bool _isTestPath(String path) {
    return (path.contains('/test/') ||
            path.contains('/integration_test/') ||
            path.contains(_testSupportPackage)) &&
        (!path.contains('/tool/') ||
            path.contains('/tool/catch_ui_lints_probe/')) &&
        !path.endsWith('.g.dart') &&
        !path.endsWith('.freezed.dart');
  }

  bool _isEventDetailPath(String path) {
    return _eventDetailPathFragments.any(path.contains);
  }

  bool _isFeaturePresentationPath(String path) {
    return path.contains('/lib/') && path.contains('/presentation/');
  }

  bool _isPresentationPath(String path) {
    return path.contains('/lib/') && path.contains('/presentation/');
  }

  bool _isSizingScannerPath(String path) {
    return !path.contains('/lib/design_fixtures/');
  }

  // Shared app UI lives in context parts (packages/<package>/lib/parts/),
  // shared pages, the platform media and dialog helpers and the app shells; feature
  // screens live in presentation folders.
  bool _isUiSystemScannerPath(String path) {
    if (!_isSizingScannerPath(path)) return false;
    return path.contains('/packages/catch_ui/lib/src/') ||
        contextPackageRoots.any((root) => path.contains('/${root}parts/')) ||
        path.contains('/packages/catch_pages/lib/') ||
        path.contains('/packages/platform/lib/media/') ||
        path.contains('/packages/platform/lib/dialogs/') ||
        path.contains('/packages/catch_pages/lib/frame/routing/shell/') ||
        path.contains('/presentation/');
  }
}

/// Flutter's own pickers and the shared ones that also draw the iOS wheel.
const _catchPickers = {
  'showDatePicker': 'showCatchDatePicker',
  'showTimePicker': 'showCatchTimePicker',
};

class _CatchUiLayoutVisitor extends SimpleAstVisitor<void> {
  _CatchUiLayoutVisitor(
    this.rule, {
    required this.ruleContext,
    required this.path,
    required this.isEventDetailPath,
    required this.isColorExemptPath,
    required this.isFeaturePresentationPath,
    required this.isPresentationPath,
    required this.isSizingScannerPath,
    required this.isUiSystemScannerPath,
    required this.isZeroDrawingPath,
  });

  final CatchUiLayoutRules rule;
  final RuleContext ruleContext;
  final String path;
  final bool isEventDetailPath;
  final bool isColorExemptPath;
  final bool isFeaturePresentationPath;
  final bool isPresentationPath;
  final bool isSizingScannerPath;
  final bool isUiSystemScannerPath;
  final bool isZeroDrawingPath;

  // The analyzer visits a library's defining file and then each of its part
  // files, and reports to whichever is current. Every text scan and line
  // lookup reads that file, so a part file's findings land in the part file.
  // visitCompilationUnit runs before any node of its unit is visited.
  late String source;
  late List<int> _lineStarts;
  Set<String> _locallyShadowedTokenNames = const <String>{};
  final Set<String> _watchedProviderVariables = <String>{};
  final Set<String> _watchedMutationVariables = <String>{};

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final unit = ruleContext.currentUnit ?? ruleContext.definingUnit;
    source = unit.content;
    _lineStarts = _computeLineStarts(source);
    _locallyShadowedTokenNames = _declaredTokenShadows(node);

    final currentPath = unit.file.path.replaceAll(r'\', '/');
    if (isZeroDrawingPath &&
        !currentPath.endsWith('.g.dart') &&
        !currentPath.endsWith('.freezed.dart')) {
      _reportNewRootSites(node);
    }

    final reportedDrawing = <AstNode>[];
    for (final site in newDrawingMigrationSites(
      node,
      currentPath,
      activeKinds: isZeroDrawingPath ? newRootDrawingKinds : null,
    )) {
      final drawing = site.node;
      if (drawing is InstanceCreationExpression) {
        // Keep one boundary diagnostic where an existing rule already fires.
        // Share their resolved names so aliases receive the same delegation.
        final typeName = _constructorTypeName(drawing);
        if (catchRawControlConstructors.contains(typeName)) {
          continue;
        }
        if (typeName == 'Image' &&
            _constructorMemberName(drawing) == 'network') {
          continue;
        }
      }
      reportedDrawing.add(drawing);
      rule.reportAtNode(
        drawing,
        diagnosticCode: CatchUiLayoutRules.noRawSurfaceShell,
      );
    }
    if (isZeroDrawingPath) {
      for (final match in _newRootDebtPattern.allMatches(source)) {
        rule.reportAtOffset(
          match.start,
          match.end - match.start,
          diagnosticCode: CatchUiLayoutRules.noAllowDebt,
        );
      }
    } else {
      for (final comment in invalidDrawingIgnores(
        node,
        source,
        reportedDrawing,
      )) {
        rule.reportAtOffset(
          comment.offset,
          comment.length,
          diagnosticCode: CatchUiLayoutRules.noAllowDebt,
        );
      }

      for (final match in _allowDebtPattern.allMatches(source)) {
        if (_isThemeIndependentArtAllow(match.start)) continue;
        rule.reportAtOffset(
          match.start,
          match.end - match.start,
          diagnosticCode: CatchUiLayoutRules.noAllowDebt,
        );
      }
    }

    if (isFeaturePresentationPath) {
      final watchedVariablePattern = RegExp(
        r'(?:final|var)\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*ref\.watch\s*\([^;]+\)\s*;',
      );
      for (final declaration in watchedVariablePattern.allMatches(source)) {
        final variable = declaration.group(1)!;
        final declarationSource = declaration.group(0)!;
        _watchedProviderVariables.add(variable);
        if (variable.toLowerCase().contains('mutation') ||
            declarationSource.contains('Mutation')) {
          _watchedMutationVariables.add(variable);
        }
        final forcedValuePattern = RegExp(
          '${RegExp.escape(variable)}\\s*\\.(?:value\\s*!|requireValue)\\b',
        );
        for (final match in forcedValuePattern.allMatches(source)) {
          rule.reportAtOffset(
            match.start,
            match.end - match.start,
            diagnosticCode: CatchUiLayoutRules.asyncRequiresStateSurface,
          );
        }
      }
    }
  }

  void _reportNewRootSites(CompilationUnit node) {
    final sites = _NewRootSites();
    node.accept(sites);
    for (final read in sites.themeReads) {
      rule.reportAtNode(
        read,
        diagnosticCode: CatchUiLayoutRules.noRawSurfaceShell,
      );
    }
    for (final text in sites.rawText) {
      rule.reportAtNode(
        text,
        diagnosticCode: CatchUiLayoutRules.textRequiresStyle,
        arguments: [
          'Use CatchText: a file under apps/*/lib or packages/catch_pages/lib draws no raw text.',
        ],
      );
    }
    for (final literal in sites.spacingLiterals) {
      rule.reportAtNode(
        literal,
        diagnosticCode: CatchUiLayoutRules.rawUiSpacing,
      );
    }
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (isFeaturePresentationPath) {
      final initializer = node.initializer;
      if (initializer != null &&
          !initializer.toSource().startsWith(
            'catchAsyncStateFromAsyncValue(',
          ) &&
          RegExp(r'\bref\.watch\s*\(').hasMatch(initializer.toSource())) {
        _watchedProviderVariables.add(node.name.lexeme);
        if (node.name.lexeme.toLowerCase().contains('mutation') ||
            initializer.toSource().contains('Mutation')) {
          _watchedMutationVariables.add(node.name.lexeme);
        }
      }
      if (initializer != null &&
          _screenGutterNamePattern.hasMatch(node.name.lexeme) &&
          _rebuildsScreenGutter(initializer)) {
        _reportAtNode(node, CatchUiLayoutRules.screenGutterUsesSemanticInsets);
      }

      final declarationList = node.parent;
      final declaredType = declarationList is VariableDeclarationList
          ? declarationList.type?.toSource().replaceAll(RegExp(r'\s+'), '')
          : null;
      if (declaredType == 'CatchTokens') {
        _reportAtNode(node, CatchUiLayoutRules.noTokensPropDrilling);
      }

      if (isSizingScannerPath &&
          !_isInsideCustomPainter(node) &&
          _isPrivateDesignConstant(node) &&
          initializer != null &&
          !_expressionUsesToken(initializer) &&
          _expressionContainsRawDesignValue(initializer)) {
        _reportAtNode(node, CatchUiLayoutRules.noLocalDesignConstant);
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = _constructorTypeName(node);
    final constructorName = _constructorMemberName(node);

    if (typeName == 'CatchField' &&
        constructorName == null &&
        !_isCatchFieldImplementationPath) {
      _reportAtNode(node, CatchUiLayoutRules.useNamedCatchFieldConstructor);
    }

    if (typeName == 'CatchField' &&
        isFeaturePresentationPath &&
        !_hasFieldCompositionAncestor(node)) {
      _reportAtNode(node, CatchUiLayoutRules.fieldRequiresSectionContext);
    }

    if (isFeaturePresentationPath &&
        const {
          'CatchDividedFieldInteractionScope',
          'CatchFieldGeometryScope',
          'CatchFieldInteractionPlaneScope',
          'CatchSectionSurface',
        }.contains(typeName)) {
      _reportAtNode(node, CatchUiLayoutRules.fieldGeometryIsSectionOwned);
    }

    if (isFeaturePresentationPath &&
        ((typeName == 'CatchField' && _hasNamedArgument(node, 'divider')) ||
            (typeName == 'CatchFieldLanes' &&
                _hasNamedArgument(node, 'gutterOwnership')))) {
      _reportAtNode(node, CatchUiLayoutRules.fieldDividerIsSectionOwned);
    }

    // Under the D24 roots the unnamed constructor is the system Section;
    // legacy screens keep choosing a named recipe.
    if (typeName == 'CatchSection' &&
        constructorName == null &&
        !isZeroDrawingPath &&
        !_isCatchSectionImplementationPath &&
        !_systemSectionContractPaths.any(path.endsWith)) {
      _reportAtNode(node, CatchUiLayoutRules.useNamedCatchSectionConstructor);
    }

    if (typeName == 'CatchSectionList' &&
        constructorName != 'panes' &&
        !_hasNamedArgument(node, 'emptyBuilder') &&
        !_hasNamedArgument(node, 'emptyStateOmitted')) {
      _reportAtNode(node, CatchUiLayoutRules.sectionListRequiresEmptyPolicy);
    }

    if (isFeaturePresentationPath &&
        typeName == 'CatchAsyncBoundary' &&
        !_hasNamedArgument(node, 'onRetry')) {
      _reportAtNode(node, CatchUiLayoutRules.asyncRequiresRetry);
    }

    if (isFeaturePresentationPath &&
        (typeName == 'CatchErrorState' ||
            typeName == 'CatchErrorScaffold' ||
            typeName == 'CatchSliverErrorState' ||
            typeName == 'CatchLocalizedErrorState' ||
            typeName == 'CatchLocalizedErrorScaffold' ||
            typeName == 'CatchLocalizedSliverErrorState') &&
        !_isInlineErrorState(node, typeName) &&
        !_hasErrorRecovery(node)) {
      _reportAtNode(node, CatchUiLayoutRules.errorStateRequiresAction);
    }

    if (typeName == 'Image' &&
        constructorName == 'network' &&
        !path.endsWith(
          '/packages/catch_ui/lib/src/primitives/catch_network_image.dart',
        )) {
      _reportAtNode(node, CatchUiLayoutRules.noRawNetworkImage);
    }

    if (!_isShellImplementationPath &&
        (typeName == 'AdaptiveTabScaffold' ||
            (typeName == 'Scaffold' && _scaffoldOwnsTabNavigation(node)))) {
      _reportAtNode(node, CatchUiLayoutRules.shellOwnsTabScaffold);
    }

    if (!_isCatchUiLibraryPath && _bottomBarSlotHosts.contains(typeName)) {
      for (final slot in _bottomBarSlots) {
        final bar = _namedArgument(node, slot);
        if (bar != null && _paintsOwnBottomBar(bar)) {
          _reportAtNode(bar, CatchUiLayoutRules.dockOwnsBottomBar);
        }
      }
    }

    if (isFeaturePresentationPath && typeName == 'LayoutBuilder') {
      _reportAtNode(node, CatchUiLayoutRules.noShellLocalMeasurement);
    }

    if (isUiSystemScannerPath &&
        !isZeroDrawingPath &&
        typeName == 'Text' &&
        !_textOwnsStyle(node) &&
        !_hasSanctionedAmbientTextAncestor(node)) {
      _reportAtNode(
        node,
        CatchUiLayoutRules.textRequiresStyle,
        arguments: [
          'App-facing Text must declare a CatchTextStyles role unless a sanctioned framework ancestor owns its typography.',
        ],
      );
    }

    if (isFeaturePresentationPath &&
        typeName == 'Center' &&
        _looksLikeRawErrorSurface(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawErrorSurface);
    }

    if (typeName == 'SizedBox') {
      if (!isZeroDrawingPath) _checkSizedBoxSpacing(node);
    } else if (_isEdgeInsetsConstructor(typeName)) {
      _checkEdgeInsetsSpacing(node);
    }

    if (isEventDetailPath && typeName == 'EventBackdropImage') {
      rule.reportAtNode(
        node,
        diagnosticCode: CatchUiLayoutRules.eventDetailPrefersPhotoThumbnail,
      );
    }

    if (catchRawControlConstructors.contains(typeName)) {
      _reportAtNode(
        node,
        CatchUiLayoutRules.noRawMaterialControl,
        arguments: [
          catchRawControlReplacements[typeName] ?? 'a Catch primitive',
        ],
      );
    }

    if (isUiSystemScannerPath &&
        catchRawButtonControlConstructors.contains(typeName) &&
        !_isAllowedPrimitiveRawButtonControl(typeName)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawButtonControl);
    }

    if (_isRawContentDimensionConstructor(node, typeName, constructorName)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawContentDimension);
    }

    if (isUiSystemScannerPath && _isRawShadowConstructor(node, typeName)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawShadow);
    }

    if (isUiSystemScannerPath && _isRawMotionConstructor(node, typeName)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawMotion);
    }

    if (isUiSystemScannerPath &&
        _isNestedRoundedRectangleSurface(node, typeName)) {
      _reportAtNode(node, CatchUiLayoutRules.noNestedRoundedRectangles);
    }

    if (isUiSystemScannerPath && _iconButtonMissingTooltip(node)) {
      _reportAtNode(node, CatchUiLayoutRules.iconButtonRequiresTooltip);
    }

    if (!isColorExemptPath && _isRawColorConstructor(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawColor);
    }

    if (typeName == 'TextStyle' &&
        !(_isCatchUiLibraryPath && _isInkOnlyTextStyle(node))) {
      _reportAtNode(node, CatchUiLayoutRules.noRawTextStyle);
    }

    final rawRadiusOffender = _rawRadiusOffender(
      typeName,
      constructorName,
      node,
    );
    if (rawRadiusOffender != null) {
      _reportAtNode(rawRadiusOffender, CatchUiLayoutRules.noRawRadius);
    }

    if (typeName == 'Column') {
      _checkSectionColumn(node);
    }
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    final name = node.name.lexeme;
    if (isCatchUiLetterSpacingArgument(node) && !_isTypographyOwnerPath) {
      _reportAtNode(node, CatchUiLayoutRules.noRawLetterSpacing);
    }

    if (!isZeroDrawingPath &&
        _spacingNamedArguments.contains(name) &&
        _isPositiveNumberLiteral(node.argumentExpression) &&
        _isSpacingContext(node)) {
      rule.reportAtNode(
        node.argumentExpression,
        diagnosticCode: CatchUiLayoutRules.rawUiSpacing,
      );
    }

    if (_isRawContentDimensionNamedArgument(node)) {
      _reportAtNode(
        node.argumentExpression,
        CatchUiLayoutRules.noRawContentDimension,
      );
    }

    if (isUiSystemScannerPath && _isRawIconSizeNamedArgument(node)) {
      _reportAtNode(node.argumentExpression, CatchUiLayoutRules.noRawIconSize);
    }

    if (isUiSystemScannerPath && _isRawAlphaNamedArgument(node)) {
      _reportAtNode(node.argumentExpression, CatchUiLayoutRules.noRawAlpha);
    }

    if (isUiSystemScannerPath && _isRawShadowNamedArgument(node)) {
      _reportAtNode(node.argumentExpression, CatchUiLayoutRules.noRawShadow);
    }

    if (isSizingScannerPath && _isRawStrokeNamedArgument(node)) {
      _reportAtNode(
        node.argumentExpression,
        CatchUiLayoutRules.noRawStrokeWidth,
      );
    }
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final operator = node.operator.type;
    if (operator == TokenType.PLUS ||
        operator == TokenType.MINUS ||
        operator == TokenType.STAR ||
        operator == TokenType.SLASH) {
      final leftIsToken = _isTokenReference(
        node.leftOperand,
        _locallyShadowedTokenNames,
      );
      final rightIsToken = _isTokenReference(
        node.rightOperand,
        _locallyShadowedTokenNames,
      );
      final leftIsNumber = _isPositiveNumberLiteral(node.leftOperand);
      final rightIsNumber = _isPositiveNumberLiteral(node.rightOperand);
      if ((leftIsToken && (rightIsToken || rightIsNumber)) ||
          (rightIsToken && leftIsNumber)) {
        rule.reportAtNode(
          node,
          diagnosticCode: CatchUiLayoutRules.noTokenArithmetic,
        );
      }
    }

    if (isUiSystemScannerPath && _isRawBreakpointComparison(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawBreakpoint);
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.name.lexeme == 'build' && !_isCatchUiLibraryPath) {
      _checkBottomBarBuild(node);
    }
    if (!isFeaturePresentationPath) return;

    final name = node.name.lexeme;
    if (name == 'build') {
      for (final finding in catchUiMutationPendingWithoutErrorFindings(node)) {
        _reportAtNode(
          finding.node,
          CatchUiLayoutRules.mutationPendingRequiresError,
          arguments: [finding.label],
        );
      }
      return;
    }
    if (!name.startsWith('_')) return;

    final returnType = node.returnType?.toSource().replaceAll(
      RegExp(r'\s+'),
      '',
    );
    if (returnType == 'Widget' ||
        returnType == 'Widget?' ||
        returnType == 'List<Widget>') {
      _reportAtNode(node, CatchUiLayoutRules.noWidgetReturningMethod);
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (!isFeaturePresentationPath) return;
    if (!node.name.lexeme.startsWith('_')) return;
    final returnType = node.returnType?.toSource().replaceAll(
      RegExp(r'\s+'),
      '',
    );
    if (returnType == 'Widget' ||
        returnType == 'Widget?' ||
        returnType == 'List<Widget>') {
      _reportAtNode(node, CatchUiLayoutRules.noWidgetReturningMethod);
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_isGoogleFontInvocation(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawFontDrift);
    }
    if (isCatchUiDirectFontBuilderInvocation(node) && !_isTypographyOwnerPath) {
      _reportAtNode(node, CatchUiLayoutRules.noDirectFontBuilder);
    }
    if (isFeaturePresentationPath && _isRepositoryProviderReach(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noPresentationRepositoryReach);
    }
    if (_isLowLevelTypographyInvocation(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noLowLevelTypographyRole);
    }
    if (isFeaturePresentationPath && _isIncompleteAsyncWhen(node)) {
      _reportAtNode(node, CatchUiLayoutRules.asyncRequiresStateSurface);
    }
    if (isFeaturePresentationPath && _isMediaQuerySizeRead(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noShellLocalMeasurement);
    }
    final picker = _catchPickers[node.methodName.name];
    if (picker != null && !_isCatchUiLibraryPath) {
      _reportAtNode(
        node,
        CatchUiLayoutRules.noRawMaterialControl,
        arguments: [picker],
      );
    }
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    if (node.function.toSource().startsWith('GoogleFonts.')) {
      _reportAtNode(node, CatchUiLayoutRules.noRawFontDrift);
    }
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (_isManualAsyncInspection(node.prefix, node.identifier.name)) {
      _reportAtNode(node, CatchUiLayoutRules.asyncRequiresStateSurface);
    }
    if (node.prefix.name == 'Sizes' &&
        _legacySpacingNamePattern.hasMatch(node.identifier.name)) {
      _reportAtNode(node, CatchUiLayoutRules.noLegacySpacingToken);
    }

    if (isUiSystemScannerPath && node.prefix.name == 'Icons') {
      _reportAtNode(node, CatchUiLayoutRules.noRawIconSource);
    }

    if (isUiSystemScannerPath && node.prefix.name == 'Curves') {
      _reportAtNode(node, CatchUiLayoutRules.noRawMotion);
    }

    if (!isColorExemptPath && _isRawColorIdentifier(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawColor);
    }
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (_isManualAsyncInspection(node.target, node.propertyName.name)) {
      _reportAtNode(node, CatchUiLayoutRules.asyncRequiresStateSurface);
    }
    if (isFeaturePresentationPath && node.propertyName.name == 'requireValue') {
      _reportAtNode(node, CatchUiLayoutRules.asyncRequiresStateSurface);
    }
    if (!isColorExemptPath && _isRawColorPropertyAccess(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawColor);
    }
  }

  @override
  void visitImportDirective(ImportDirective node) {
    if (!isPresentationPath || _isPlatformImportOwnerPath) return;
    final uri = node.uri.stringValue;
    if (uri == null || !uri.startsWith('package:')) return;
    final packageName = uri.substring('package:'.length).split('/').first;
    if (_platformPackages.contains(packageName)) {
      _reportAtNode(node, CatchUiLayoutRules.noPresentationPlatformImport);
    }
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (catchUiLintFontFamilies.contains(node.value) &&
        _isFontFamilyNamedArgument(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawFontDrift);
    }

    if (isFeaturePresentationPath && _isRawAssetPathLiteral(node)) {
      _reportAtNode(node, CatchUiLayoutRules.noRawAssetPath);
    }
  }

  bool _isThemeIndependentArtAllow(int offset) {
    final isKnownArtPath = path.endsWith(
      '/packages/catch_ui/lib/src/primitives/catch_graded_image.dart',
    );
    return isKnownArtPath &&
        _lineForOffsetText(offset).contains('theme-independent art');
  }

  bool _rebuildsScreenGutter(Expression expression) {
    final text = expression.toSource();
    if (!text.contains('EdgeInsets')) return false;
    final gutterRefs = RegExp(
      r'CatchSpacing\.(?:s5|screenPx)',
    ).allMatches(text).length;
    return gutterRefs >= 2;
  }

  bool _hasFieldCompositionAncestor(InstanceCreationExpression node) {
    if (_isCatchFieldImplementationPath) return true;
    var current = node.parent;
    while (current != null) {
      if (current is NamedArgument &&
          (current.name.lexeme == 'fieldRows' ||
              current.name.lexeme == 'fields')) {
        return true;
      }
      if (current is InstanceCreationExpression) {
        final typeName = _constructorTypeName(current);
        if (typeName == 'CatchSection' || typeName == 'CatchFieldLanes') {
          return true;
        }
      }
      if (current is FunctionDeclaration &&
          current.returnType?.toSource() == 'CatchField') {
        return true;
      }
      if (current is MethodDeclaration ||
          current is FunctionDeclaration ||
          current is CompilationUnit) {
        return false;
      }
      current = current.parent;
    }
    return false;
  }

  /// A feature bottom bar (a class named like one) whose build returns its
  /// own fill or safe-area wrapper instead of a CatchDock.
  void _checkBottomBarBuild(MethodDeclaration node) {
    final owner = node.thisOrAncestorOfType<ClassDeclaration>();
    final name = owner?.namePart.typeName.lexeme;
    if (name == null || !_bottomBarClassSuffixes.any(name.endsWith)) return;
    final body = node.body;
    final returned = switch (body) {
      ExpressionFunctionBody(:final expression) => [expression],
      BlockFunctionBody(:final block) => [
        for (final statement in block.statements)
          if (statement is ReturnStatement) ?statement.expression,
      ],
      _ => const <Expression>[],
    };
    for (final expression in returned) {
      if (_paintsOwnBottomBar(expression)) {
        _reportAtNode(expression, CatchUiLayoutRules.dockOwnsBottomBar);
      }
    }
  }

  /// Whether [bar], in any branch of a conditional, is a widget that paints
  /// a fill or insets itself from the home indicator: the dock's job.
  bool _paintsOwnBottomBar(Expression bar) {
    final expression = bar.unParenthesized;
    if (expression is ConditionalExpression) {
      return _paintsOwnBottomBar(expression.thenExpression) ||
          _paintsOwnBottomBar(expression.elseExpression);
    }
    return expression is InstanceCreationExpression &&
        _bottomBarPaintingTypes.contains(_constructorTypeName(expression));
  }

  bool get _isCatchUiLibraryPath => path.contains('/packages/catch_ui/lib/');

  bool _scaffoldOwnsTabNavigation(InstanceCreationExpression node) {
    final bottomNavigation = _namedArgument(node, 'bottomNavigationBar');
    if (bottomNavigation == null) return false;
    return RegExp(
      r'\b(?:BottomNavigationBar|NavigationBar|CupertinoTabBar|CatchTabBar|AdaptiveTabScaffold)\s*\(',
    ).hasMatch(bottomNavigation.toSource());
  }

  bool _looksLikeRawErrorSurface(InstanceCreationExpression node) {
    final text = node.toSource();
    return RegExp(
      r'''\bText\s*\(\s*(?:const\s+)?['"][^'"]*(?:unable|not found|failed|error|try again|unavailable)''',
      caseSensitive: false,
    ).hasMatch(text);
  }

  bool _isRepositoryProviderReach(MethodInvocation node) {
    if (_isPlatformImportOwnerPath) return false;
    if (node.target?.toSource() != 'ref') return false;
    if (node.methodName.name != 'watch' &&
        node.methodName.name != 'read' &&
        node.methodName.name != 'listen') {
      return false;
    }
    return RegExp(
      r'\b[A-Za-z_][A-Za-z0-9_]*RepositoryProvider\b',
    ).hasMatch(node.argumentList.toSource());
  }

  bool _isLowLevelTypographyInvocation(MethodInvocation node) {
    // Inside Catch UI each component is the surface that owns its roles, so
    // the rule holds for the library's callers, not the library.
    if (_isCatchUiLibraryPath) return false;
    if (_typographySpecimenPaths.any(path.endsWith)) return false;
    return node.target?.toSource() == 'CatchTextStyles' &&
        _lowLevelTypographyRoles.contains(node.methodName.name);
  }

  bool _isIncompleteAsyncWhen(MethodInvocation node) {
    if (node.methodName.name != 'when') return false;
    final target = node.target;
    final targetSource = target?.toSource();
    if (targetSource == null) return false;
    final isWatchedVariable =
        target is SimpleIdentifier &&
        _watchedProviderVariables.contains(target.name);
    if (!isWatchedVariable && !targetSource.contains('ref.watch(')) {
      return false;
    }
    final names = <String>{
      for (final argument in node.argumentList.arguments)
        if (argument is NamedArgument) argument.name.lexeme,
    };
    return !names.contains('loading') || !names.contains('error');
  }

  bool _isManualAsyncInspection(Expression? target, String member) {
    if (!isFeaturePresentationPath ||
        !_manualAsyncSnapshotMembers.contains(member) ||
        target == null) {
      return false;
    }
    // A provider that already composes its reads into a CatchAsyncState is
    // the state surface this rule asks for; its flags are the contract.
    if (target.staticType?.element?.name == 'CatchAsyncState') return false;
    if (target is SimpleIdentifier) {
      return _watchedProviderVariables.contains(target.name) &&
          !_watchedMutationVariables.contains(target.name);
    }
    return target.toSource().contains('ref.watch(');
  }

  bool _isMediaQuerySizeRead(MethodInvocation node) {
    if (node.target?.toSource() != 'MediaQuery' ||
        node.methodName.name != 'of') {
      return false;
    }
    final parent = node.parent;
    return parent is PropertyAccess && parent.propertyName.name == 'size';
  }

  bool get _isPlatformImportOwnerPath {
    return path.endsWith('_controller.dart') ||
        path.endsWith('_service.dart') ||
        path.endsWith('_repository.dart') ||
        path.endsWith('_provider.dart') ||
        path.endsWith('_actions.dart') ||
        path.endsWith('_lookup.dart') ||
        path.endsWith('_view_model.dart');
  }

  bool _isPrivateDesignConstant(VariableDeclaration node) {
    final name = node.name.lexeme;
    if (!name.startsWith('_')) return false;

    final parent = node.parent;
    if (parent is! VariableDeclarationList) return false;

    final keyword = parent.keyword?.lexeme;
    if (keyword != 'const' && keyword != 'final') return false;

    final lowerName = name.toLowerCase();
    return _localDesignConstantWords.any(lowerName.contains);
  }

  bool _isInsideCustomPainter(AstNode node) {
    var current = node.parent;
    while (current != null) {
      if (current is ClassDeclaration) {
        final extendsClause = current.extendsClause;
        return extendsClause?.superclass.name.lexeme == 'CustomPainter';
      }
      current = current.parent;
    }
    return false;
  }

  bool _expressionUsesToken(Expression expression) {
    final text = expression.toSource();
    if (_isTokenReference(expression, _locallyShadowedTokenNames)) return true;
    return _tokenPrefixes.any(
          (prefix) =>
              !_locallyShadowedTokenNames.contains(prefix) &&
              text.contains('$prefix.'),
        ) ||
        text.contains('ActivityPalette.') ||
        text.contains('CatchFonts.') ||
        text.contains('CatchTextStyles.') ||
        text.contains('Sizes.');
  }

  bool _expressionContainsRawDesignValue(Expression expression) {
    final text = expression.toSource();
    if (RegExp(
      r'\b(?:Color|Duration|Size|Offset|EdgeInsets(?:Directional|Geometry)?|BorderRadius|Radius)\b',
    ).hasMatch(text)) {
      return true;
    }
    if (RegExp(r'\b(?:Colors|CupertinoColors|Curves|Icons)\.').hasMatch(text)) {
      return true;
    }

    for (final match in RegExp(
      r'(?<![A-Za-z0-9_])-?\d+(?:\.\d+)?(?![A-Za-z0-9_])',
    ).allMatches(text)) {
      final value = double.tryParse(match.group(0)!);
      if (value != null && value.abs() > _hairlineLiteralLimit) return true;
    }

    return false;
  }

  bool _isRawContentDimensionConstructor(
    InstanceCreationExpression node,
    String typeName,
    String? constructorName,
  ) {
    if (!isSizingScannerPath) return false;

    if (typeName == 'Size') {
      if (constructorName != null && constructorName != 'square') {
        return false;
      }
      return node.argumentList.arguments.any(
        (argument) => argument is Expression && _isNumberAtLeast(argument, 4),
      );
    }

    // Inside Catch UI, constraints computed from a measured size are the
    // component's layout; only a literal extent is raw there. Callers keep
    // every tight constraint off their screens.
    if (typeName == 'BoxConstraints') {
      return (constructorName == 'tight' ||
              constructorName == 'tightFor' ||
              constructorName == 'expand') &&
          (!_isCatchUiLibraryPath ||
              _containsNumberAtLeast(node.argumentList, 4));
    }

    return false;
  }

  bool _isRawContentDimensionNamedArgument(NamedArgument node) {
    if (!isSizingScannerPath) return false;

    final name = node.name.lexeme;
    if (name != 'height' && name != 'width' && name != 'dimension') {
      return false;
    }
    if (!_isNumberAtLeast(node.argumentExpression, 4)) return false;
    return !_isIconConstructorContext(node);
  }

  bool _isRawIconSizeNamedArgument(NamedArgument node) {
    final name = node.name.lexeme;
    if (name == 'iconSize') return _isNumberAtLeast(node.argumentExpression, 4);
    if (name != 'size') return false;
    if (!_isNumberAtLeast(node.argumentExpression, 4)) return false;

    final constructorType = _ancestorConstructorType(node);
    return constructorType == 'Icon' || constructorType == 'IconThemeData';
  }

  bool _isRawAlphaNamedArgument(NamedArgument node) {
    final name = node.name.lexeme;
    if (name != 'alpha' && name != 'opacity') return false;
    return _isNumberBetween(node.argumentExpression, min: 0, max: 1);
  }

  bool _isRawShadowConstructor(
    InstanceCreationExpression node,
    String typeName,
  ) {
    return typeName == 'BoxShadow';
  }

  bool _isRawShadowNamedArgument(NamedArgument node) {
    final name = node.name.lexeme;
    if (name == 'elevation') {
      return _isNumberAtLeast(node.argumentExpression, 1);
    }
    if (name == 'shadowColor') {
      return _isRawColorExpression(node.argumentExpression);
    }
    return false;
  }

  bool _isRawStrokeNamedArgument(NamedArgument node) {
    if (_isInsideCustomPainter(node)) return false;

    final name = node.name.lexeme;
    final constructorType = _ancestorConstructorType(node);
    if (constructorType == null) return false;

    if (name == 'width') {
      if (constructorType != 'BorderSide' &&
          constructorType != 'Border' &&
          constructorType != 'CatchBorderSpec') {
        return false;
      }
      return _containsPositiveNumberLiteral(node.argumentExpression);
    }

    if (name == 'borderWidth' || name == 'strokeWidth') {
      return _containsPositiveNumberLiteral(node.argumentExpression);
    }

    if (name == 'thickness') {
      return constructorType == 'Divider' ||
              constructorType == 'VerticalDivider'
          ? _containsPositiveNumberLiteral(node.argumentExpression)
          : false;
    }

    return false;
  }

  bool _isRawMotionConstructor(
    InstanceCreationExpression node,
    String typeName,
  ) {
    // Inside Catch UI a duration read from data, such as a countdown's
    // length, is not a motion value; only a literal one is. Callers take every
    // duration from CatchMotion.
    if (typeName == 'Duration') {
      return !isCatchUiDateArithmeticDuration(node) &&
          (!_isCatchUiLibraryPath ||
              _containsPositiveNumberLiteral(node.argumentList));
    }
    if (typeName != 'CurveTween') return false;
    return node.toSource().contains('Curves.');
  }

  bool _isNestedRoundedRectangleSurface(
    InstanceCreationExpression node,
    String typeName,
  ) {
    if (!_isRoundedRectangleSurface(node, typeName)) return false;

    var current = node.parent;
    while (current != null) {
      if (current is InstanceCreationExpression &&
          _isRoundedRectangleSurface(current, _constructorTypeName(current))) {
        return true;
      }

      if (current is Statement ||
          current is FunctionBody ||
          current is ClassDeclaration ||
          current is CompilationUnit) {
        return false;
      }

      current = current.parent;
    }

    return false;
  }

  bool _isRoundedRectangleSurface(
    InstanceCreationExpression node,
    String typeName,
  ) {
    if (_isRoundedAffordanceConstructor(typeName)) return false;

    // The system CatchSurface nests by design (a tile in a tile is the
    // nested block).

    if (typeName == 'CatchSection') {
      return _isContainedCatchSection(node);
    }

    // CatchField's closed row/underline/bare variants have no rounded shell.
    // Contained fields inherit the section's rectangular press band.
    if (typeName == 'CatchField') return false;

    if (typeName == 'Card') return true;

    if (typeName == 'Material') {
      return _hasNamedArgument(node, 'borderRadius') ||
          _namedArgumentSourceContains(node, 'shape', 'RoundedRectangleBorder');
    }

    if (!_surfaceShellConstructors.contains(typeName)) return false;
    return _hasRoundedRectangleDecoration(node);
  }

  bool _isRoundedAffordanceConstructor(String typeName) {
    return _roundedAffordanceConstructors.contains(typeName) ||
        _roundedAffordanceNameFragments.any(typeName.contains);
  }

  bool _isAllowedPrimitiveRawButtonControl(String typeName) {
    return (_isCatchFieldImplementationPath &&
            (typeName == 'TextField' || typeName == 'TextFormField')) ||
        (_isCatchMenuImplementationPath && typeName == 'MenuAnchor') ||
        (_isCatchTextInputImplementationPath && typeName == 'TextField') ||
        (_isCatchRangeInputImplementationPath && typeName == 'RangeSlider') ||
        (_isCatchSliderInputImplementationPath && typeName == 'Slider') ||
        (_isCatchButtonImplementationPath && typeName == 'TextButton');
  }

  bool _isContainedCatchSection(InstanceCreationExpression node) {
    return _constructorMemberName(node) == 'contained';
  }

  bool _hasRoundedRectangleDecoration(InstanceCreationExpression node) {
    final decoration = _namedArgument(node, 'decoration');
    if (decoration is! InstanceCreationExpression) return false;
    if (_constructorTypeName(decoration) != 'BoxDecoration') return false;

    final text = decoration.toSource();
    if (text.contains('shape: BoxShape.circle')) return false;
    if (text.contains('CatchRadius.pill')) return false;
    return text.contains('borderRadius:') ||
        text.contains('RoundedRectangleBorder');
  }

  bool _hasNamedArgument(InstanceCreationExpression node, String name) {
    return _namedArgument(node, name) != null;
  }

  bool _hasErrorRecovery(InstanceCreationExpression node) {
    final retry = _namedArgument(node, 'onRetry');
    if (retry != null && retry is! NullLiteral) return true;
    final actions = _namedArgument(node, 'actions');
    return actions != null &&
        actions is! NullLiteral &&
        (actions is! ListLiteral || actions.elements.isNotEmpty);
  }

  bool _isInlineErrorState(InstanceCreationExpression node, String typeName) {
    if (typeName != 'CatchErrorState' &&
        typeName != 'CatchLocalizedErrorState') {
      return false;
    }
    // These recipes inherit recovery from the surrounding section. Resolve
    // the enum owner so a matching spelling from another API cannot opt out.
    final mode = _namedArgument(node, 'mode');
    final element = switch (mode) {
      PrefixedIdentifier() => mode.element,
      PropertyAccess() => mode.propertyName.element,
      SimpleIdentifier() => mode.element,
      _ => null,
    };
    return element?.enclosingElement?.name == 'CatchErrorStateMode' &&
        element?.library?.uri.toString() ==
            'package:catch_ui/src/components/catch_error_state_mode.dart' &&
        const {'inline', 'compact'}.contains(element?.name);
  }

  bool _namedArgumentSourceContains(
    InstanceCreationExpression node,
    String name,
    String text,
  ) {
    final expression = _namedArgument(node, name);
    return expression != null && expression.toSource().contains(text);
  }

  bool _isRawBreakpointComparison(BinaryExpression node) {
    final operator = node.operator.type;
    if (operator != TokenType.LT &&
        operator != TokenType.LT_EQ &&
        operator != TokenType.GT &&
        operator != TokenType.GT_EQ) {
      return false;
    }

    return (_looksLikeWidthExpression(node.leftOperand) &&
            _isNumberAtLeast(node.rightOperand, 100)) ||
        (_looksLikeWidthExpression(node.rightOperand) &&
            _isNumberAtLeast(node.leftOperand, 100));
  }

  bool _looksLikeWidthExpression(Expression expression) {
    final text = expression.toSource();
    return RegExp(
      r'\b(?:constraints\.(?:maxWidth|minWidth)|MediaQuery\.of\(context\)\.size\.width|size\.width|width)\b',
    ).hasMatch(text);
  }

  bool _isRawColorExpression(Expression expression) {
    if (expression is InstanceCreationExpression) {
      return _isRawColorConstructor(expression);
    }
    if (expression is PrefixedIdentifier) {
      return _isRawColorIdentifier(expression);
    }
    if (expression is PropertyAccess) {
      return _isRawColorPropertyAccess(expression);
    }
    return false;
  }

  bool _isIconConstructorContext(AstNode node) {
    final constructorType = _ancestorConstructorType(node);
    return constructorType == 'Icon' || constructorType == 'IconThemeData';
  }

  Expression? _namedArgument(InstanceCreationExpression node, String name) {
    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == name) {
        return argument.argumentExpression;
      }
    }
    return null;
  }

  String? _ancestorConstructorType(AstNode node) {
    var current = node.parent;
    while (current != null) {
      if (current is InstanceCreationExpression) {
        return _constructorTypeName(current);
      }
      if (current is Statement || current is CollectionElement) return null;
      current = current.parent;
    }
    return null;
  }

  void _checkSizedBoxSpacing(InstanceCreationExpression node) {
    for (final argument in node.argumentList.arguments) {
      if (argument is! NamedArgument) continue;
      final name = argument.name.lexeme;
      if ((name == 'height' || name == 'width') &&
          _isPositiveNumberLiteral(argument.argumentExpression)) {
        rule.reportAtNode(
          argument.argumentExpression,
          diagnosticCode: CatchUiLayoutRules.rawUiSpacing,
        );
      }
    }
  }

  void _checkEdgeInsetsSpacing(InstanceCreationExpression node) {
    if (isFeaturePresentationPath &&
        !_isNamedInsetContract(node) &&
        _edgeInsetsUsesLowLevelSpacing(node)) {
      _reportAtNode(node, CatchUiLayoutRules.preferSemanticInsets);
    }

    if (isZeroDrawingPath) return;
    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument) {
        if (_isPositiveNumberLiteral(argument.argumentExpression)) {
          rule.reportAtNode(
            argument.argumentExpression,
            diagnosticCode: CatchUiLayoutRules.rawUiSpacing,
          );
        }
      } else if (_isPositiveNumberLiteral(argument.argumentExpression)) {
        rule.reportAtNode(
          argument.argumentExpression,
          diagnosticCode: CatchUiLayoutRules.rawUiSpacing,
        );
      }
    }
  }

  bool _edgeInsetsUsesLowLevelSpacing(InstanceCreationExpression node) {
    for (final argument in node.argumentList.arguments) {
      if (_usesCatchSpacing(argument.argumentExpression)) return true;
    }
    return false;
  }

  bool _isNamedInsetContract(InstanceCreationExpression node) {
    var current = node.parent;
    while (current != null) {
      if (current is VariableDeclaration ||
          current is FormalParameterDefaultClause) {
        return true;
      }
      if (current is Statement ||
          current is InstanceCreationExpression ||
          current is MethodInvocation) {
        return false;
      }
      current = current.parent;
    }
    return false;
  }

  void _checkSectionColumn(InstanceCreationExpression node) {
    final children = _childrenArgument(node);
    if (children == null || children.elements.length < 3) return;

    var sectionLikeChildren = 0;
    var hasManualGap = false;

    for (final element in children.elements) {
      final expression = element is Expression ? element : null;
      if (expression == null) continue;
      final childName = _expressionTypeName(expression);
      if (childName.endsWith('Section') || childName.contains('Section')) {
        sectionLikeChildren += 1;
      }
      if (childName == 'SizedBox') {
        hasManualGap = true;
      }
    }

    if (sectionLikeChildren >= 2 && hasManualGap) {
      rule.reportAtNode(
        node,
        diagnosticCode: CatchUiLayoutRules.useSectionList,
      );
    }
  }

  bool _isRawColorConstructor(InstanceCreationExpression node) {
    if (_constructorTypeName(node) != 'Color') return false;

    final constructorName = _constructorMemberName(node);
    if (constructorName == null) {
      final arguments = node.argumentList.arguments;
      if (arguments.isEmpty) return false;

      final firstArgument = arguments.first;
      if (firstArgument is IntegerLiteral &&
          _isTransparentColorLiteral(firstArgument)) {
        return false;
      }
      return true;
    }

    return constructorName == 'fromARGB' || constructorName == 'fromRGBO';
  }

  Expression? _rawRadiusOffender(
    String typeName,
    String? constructorName,
    InstanceCreationExpression node,
  ) {
    if (typeName == 'Radius') {
      if (_isBorderRadiusRadiusArgument(node)) return null;
      if (constructorName != 'circular' && constructorName != 'elliptical') {
        return null;
      }
      return _firstPositiveNumberArgument(node.argumentList.arguments);
    }

    if (typeName == 'BorderRadius') {
      if (constructorName == 'circular') {
        return _firstPositiveNumberArgument(node.argumentList.arguments);
      }
      if (constructorName == 'all' ||
          constructorName == 'only' ||
          constructorName == 'vertical' ||
          constructorName == 'horizontal') {
        return _firstRawRadiusConstructorArgument(node.argumentList.arguments);
      }
    }

    return null;
  }

  Expression? _firstPositiveNumberArgument(NodeList<Argument> nodes) {
    for (final node in nodes) {
      final expression = node.argumentExpression;
      if (_isPositiveNumberLiteral(expression)) return expression;
    }
    return null;
  }

  Expression? _firstRawRadiusConstructorArgument(NodeList<Argument> nodes) {
    for (final node in nodes) {
      final expression = node.argumentExpression;
      if (expression is! InstanceCreationExpression) continue;
      if (_constructorTypeName(expression) != 'Radius') continue;
      final constructorName = _constructorMemberName(expression);
      if (constructorName != 'circular' && constructorName != 'elliptical') {
        continue;
      }
      if (_firstPositiveNumberArgument(expression.argumentList.arguments) !=
          null) {
        return expression;
      }
    }
    return null;
  }

  bool _isBorderRadiusRadiusArgument(InstanceCreationExpression node) {
    final parent = node.parent;
    final borderRadius = parent is NamedArgument
        ? parent.parent?.parent
        : parent?.parent;
    if (borderRadius is! InstanceCreationExpression) return false;
    if (_constructorTypeName(borderRadius) != 'BorderRadius') return false;
    final constructorName = _constructorMemberName(borderRadius);
    return constructorName == 'all' ||
        constructorName == 'only' ||
        constructorName == 'vertical' ||
        constructorName == 'horizontal';
  }

  bool _isGoogleFontInvocation(MethodInvocation node) {
    final methodName = node.methodName.name;
    if (methodName == 'getFont') return true;

    final target = node.target;
    return (target is SimpleIdentifier && target.name == 'GoogleFonts') ||
        node.toSource().startsWith('GoogleFonts.');
  }

  bool _isRawColorIdentifier(PrefixedIdentifier node) {
    final prefix = node.prefix.name;
    if (prefix != 'Colors' && prefix != 'CupertinoColors') return false;

    return isZeroDrawingPath || node.identifier.name != 'transparent';
  }

  bool _isRawColorPropertyAccess(PropertyAccess node) {
    final target = node.target;
    if (target is! SimpleIdentifier) return false;
    if (target.name != 'Colors' && target.name != 'CupertinoColors') {
      return false;
    }

    return isZeroDrawingPath || node.propertyName.name != 'transparent';
  }

  bool _isFontFamilyNamedArgument(SimpleStringLiteral node) {
    final parent = node.parent;
    return parent is NamedArgument && parent.name.lexeme == 'fontFamily';
  }

  bool _isRawAssetPathLiteral(SimpleStringLiteral node) {
    if (!node.value.startsWith('assets/')) return false;

    final argumentList = node.parent;
    if (argumentList is! ArgumentList) return false;

    final invocation = argumentList.parent;
    if (invocation is InstanceCreationExpression) {
      final typeName = _constructorTypeName(invocation);
      final constructorName = _constructorMemberName(invocation);
      return _assetPathConstructors.contains(typeName) ||
          ((typeName == 'Image' || typeName == 'SvgPicture') &&
              constructorName == 'asset');
    }
    if (invocation is MethodInvocation) {
      final methodName = invocation.methodName.name;
      final target = invocation.target;
      final targetName = target?.toSource();
      if (methodName == 'asset') {
        return targetName == 'Image' || targetName == 'SvgPicture';
      }
      if (methodName == 'load' || methodName == 'loadString') {
        return targetName == 'rootBundle';
      }
    }
    return false;
  }

  bool _iconButtonMissingTooltip(InstanceCreationExpression node) {
    if (_constructorTypeName(node) != 'IconButton') return false;
    if (_namedArgument(node, 'tooltip') != null) return false;
    return !_hasSemanticAncestor(node);
  }

  bool _hasSemanticAncestor(AstNode node) {
    var current = node.parent;
    while (current != null) {
      if (current is InstanceCreationExpression) {
        final typeName = _constructorTypeName(current);
        if (typeName == 'Semantics' || typeName == 'Tooltip') return true;
      }
      if (current is Statement || current is CollectionElement) return false;
      current = current.parent;
    }
    return false;
  }

  void _reportAtNode(
    AstNode node,
    LintCode diagnosticCode, {
    List<Object> arguments = const [],
  }) {
    if (diagnosticCode != CatchUiLayoutRules.noAllowDebt &&
        _hasUiAllowComment(node)) {
      return;
    }

    rule.reportAtNode(
      node,
      diagnosticCode: diagnosticCode,
      arguments: arguments,
    );
  }

  bool _hasUiAllowComment(AstNode node) {
    final line = _lineForOffset(node.offset);
    return _lineContainsUiAllow(line) || _lineContainsUiAllow(line - 1);
  }

  bool get _isCatchFieldImplementationPath {
    return path.endsWith(
      '/packages/catch_ui/lib/src/components/catch_field.dart',
    );
  }

  bool get _isCatchSectionImplementationPath {
    return path.endsWith(
      '/packages/catch_ui/lib/src/components/catch_section.dart',
    );
  }

  bool get _isCatchMenuImplementationPath {
    return path.endsWith(
      '/packages/catch_ui/lib/src/components/catch_menu.dart',
    );
  }

  bool get _isCatchButtonImplementationPath {
    return path.endsWith(
      '/packages/catch_ui/lib/src/components/catch_button.dart',
    );
  }

  bool get _isCatchTextInputImplementationPath {
    return path.endsWith(
      '/packages/catch_ui/lib/src/primitives/catch_text_input.dart',
    );
  }

  bool get _isCatchRangeInputImplementationPath {
    return path.endsWith(
      '/packages/catch_ui/lib/src/components/catch_range_input.dart',
    );
  }

  bool get _isCatchSliderInputImplementationPath {
    return path.endsWith(
      '/packages/catch_ui/lib/src/components/catch_slider_input.dart',
    );
  }

  bool get _isTypographyOwnerPath => _typographyOwnerPaths.any(path.endsWith);

  bool _isInkOnlyTextStyle(InstanceCreationExpression node) {
    final arguments = node.argumentList.arguments;
    return arguments.isNotEmpty &&
        arguments.every(
          (argument) =>
              argument is NamedArgument &&
              _inkOnlyTextStyleArguments.contains(argument.name.lexeme),
        );
  }

  bool get _isShellImplementationPath {
    return path.endsWith(
      '/apps/consumer/lib/routing/shell/consumer_tab_layout.dart',
    );
  }

  int _lineForOffset(int offset) {
    var low = 0;
    var high = _lineStarts.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final lineStart = _lineStarts[mid];
      if (lineStart > offset) {
        high = mid - 1;
      } else {
        if (mid == _lineStarts.length - 1 || _lineStarts[mid + 1] > offset) {
          return mid;
        }
        low = mid + 1;
      }
    }
    return 0;
  }

  bool _lineContainsUiAllow(int line) {
    if (line < 0 || line >= _lineStarts.length) return false;
    return _allowDebtPattern.hasMatch(_textForLine(line));
  }

  String _lineForOffsetText(int offset) {
    return _textForLine(_lineForOffset(offset));
  }

  String _textForLine(int line) {
    final start = _lineStarts[line];
    final end = line + 1 < _lineStarts.length
        ? _lineStarts[line + 1]
        : source.length;
    return source.substring(start, end);
  }

  ListLiteral? _childrenArgument(InstanceCreationExpression node) {
    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument &&
          argument.name.lexeme == 'children' &&
          argument.argumentExpression is ListLiteral) {
        return argument.argumentExpression as ListLiteral;
      }
    }
    return null;
  }

  bool _isSpacingContext(AstNode node) {
    var current = node.parent;
    while (current != null) {
      if (current is InstanceCreationExpression) {
        final typeName = _constructorTypeName(current);
        return typeName == 'SizedBox' ||
            typeName.startsWith('EdgeInsets') ||
            typeName == 'SliverGridDelegateWithFixedCrossAxisCount' ||
            typeName == 'SliverGridDelegateWithMaxCrossAxisExtent' ||
            typeName == 'Wrap';
      }
      if (current is MethodInvocation) {
        final methodName = current.methodName.name;
        return methodName == 'all' ||
            methodName == 'only' ||
            methodName == 'symmetric' ||
            methodName == 'fromLTRB';
      }
      current = current.parent;
    }
    return false;
  }
}

String _constructorTypeName(InstanceCreationExpression node) {
  final resolvedName = node.constructorName.element?.enclosingElement.name;
  if (resolvedName != null && resolvedName.isNotEmpty) return resolvedName;
  final raw = node.constructorName.type.toSource();
  return raw.split('<').first.split('.').last;
}

bool isCatchUiDateArithmeticDuration(InstanceCreationExpression node) {
  final parent = node.parent;
  if (parent is! ArgumentList) return false;
  if (parent.arguments.length != 1 || parent.arguments.first != node) {
    return false;
  }

  final invocation = parent.parent;
  if (invocation is! MethodInvocation) return false;
  final methodName = invocation.methodName.name;
  if (methodName != 'add' && methodName != 'subtract') return false;
  return invocation.target != null;
}

bool _isEdgeInsetsConstructor(String typeName) {
  return typeName == 'EdgeInsets' || typeName == 'EdgeInsetsDirectional';
}

bool isCatchUiDirectFontBuilderInvocation(MethodInvocation node) {
  final target = node.target;
  return target is SimpleIdentifier && target.name == 'CatchFonts';
}

bool isCatchUiLetterSpacingArgument(NamedArgument node) {
  return node.name.lexeme == 'letterSpacing';
}

bool _isPositiveNumberLiteral(Expression expression) {
  if (expression is IntegerLiteral) {
    return (expression.value ?? 0) > _hairlineLiteralLimit;
  }
  if (expression is DoubleLiteral) {
    return expression.value > _hairlineLiteralLimit;
  }
  return false;
}

bool _isNumberAtLeast(Expression expression, double minimum) {
  final value = _numberLiteralValue(expression);
  return value != null && value >= minimum;
}

bool _containsNumberAtLeast(AstNode node, double minimum) {
  if (node is Expression) {
    final value = _numberLiteralValue(node);
    if (value != null) return value >= minimum;
  }
  for (final entity in node.childEntities) {
    if (entity is AstNode && _containsNumberAtLeast(entity, minimum)) {
      return true;
    }
  }
  return false;
}

bool _containsPositiveNumberLiteral(AstNode expression) {
  if (expression is Expression) {
    final directValue = _numberLiteralValue(expression);
    if (directValue != null) return directValue > 0;
  }

  for (final entity in expression.childEntities) {
    if (entity is AstNode && _containsPositiveNumberLiteral(entity)) {
      return true;
    }
  }
  return false;
}

bool _isNumberBetween(
  Expression expression, {
  required double min,
  required double max,
}) {
  final value = _numberLiteralValue(expression);
  return value != null && value >= min && value <= max;
}

double? _numberLiteralValue(Expression expression) {
  if (expression is IntegerLiteral) return expression.value?.toDouble();
  if (expression is DoubleLiteral) return expression.value;
  if (expression is PrefixExpression &&
      expression.operator.type == TokenType.MINUS) {
    final operandValue = _numberLiteralValue(expression.operand);
    return operandValue == null ? null : -operandValue;
  }
  if (expression is ParenthesizedExpression) {
    return _numberLiteralValue(expression.expression);
  }
  return null;
}

bool _isTokenReference(
  Expression expression, [
  Set<String> shadowedTokenNames = const <String>{},
]) {
  bool isSanctionedTokenName(String name) =>
      _tokenSourceNames.contains(name) && !shadowedTokenNames.contains(name);

  if (expression is SimpleIdentifier) {
    return isSanctionedTokenName(expression.name);
  }
  if (expression is PrefixedIdentifier) {
    return isSanctionedTokenName(expression.prefix.name) ||
        isSanctionedTokenName(expression.identifier.name);
  }
  if (expression is PropertyAccess) {
    final target = expression.target;
    return isSanctionedTokenName(expression.propertyName.name) ||
        (target != null && _isTokenReference(target, shadowedTokenNames));
  }
  if (expression is MethodInvocation) {
    final target = expression.target;
    return target is SimpleIdentifier &&
        !shadowedTokenNames.contains('CatchTokens') &&
        target.name == 'CatchTokens' &&
        expression.methodName.name == 'of';
  }
  if (expression is ParenthesizedExpression) {
    return _isTokenReference(expression.expression, shadowedTokenNames);
  }
  return false;
}

Set<String> _declaredTokenShadows(CompilationUnit node) {
  final shadows = <String>{};

  void addIfShadowed(String? name) {
    if (name != null && _tokenSourceNames.contains(name)) {
      shadows.add(name);
    }
  }

  for (final declaration in node.declarations) {
    if (declaration is ClassDeclaration) {
      addIfShadowed(declaration.namePart.typeName.lexeme);
    } else if (declaration is EnumDeclaration) {
      addIfShadowed(declaration.namePart.typeName.lexeme);
    } else if (declaration is ExtensionDeclaration) {
      addIfShadowed(declaration.name?.lexeme);
    } else if (declaration is FunctionDeclaration) {
      addIfShadowed(declaration.name.lexeme);
    } else if (declaration is MixinDeclaration) {
      addIfShadowed(declaration.name.lexeme);
    } else if (declaration is TopLevelVariableDeclaration) {
      for (final variable in declaration.variables.variables) {
        addIfShadowed(variable.name.lexeme);
      }
    }
  }

  return shadows;
}

bool _usesCatchSpacing(Expression expression) {
  if (expression is PrefixedIdentifier) {
    return expression.prefix.name == 'CatchSpacing';
  }
  if (expression is PropertyAccess) {
    final target = expression.target;
    if (target is SimpleIdentifier && target.name == 'CatchSpacing') {
      return true;
    }
    return target != null && _usesCatchSpacing(target);
  }
  if (expression is BinaryExpression) {
    return _usesCatchSpacing(expression.leftOperand) ||
        _usesCatchSpacing(expression.rightOperand);
  }
  if (expression is ConditionalExpression) {
    return _usesCatchSpacing(expression.condition) ||
        _usesCatchSpacing(expression.thenExpression) ||
        _usesCatchSpacing(expression.elseExpression);
  }
  if (expression is ParenthesizedExpression) {
    return _usesCatchSpacing(expression.expression);
  }
  return false;
}

String _expressionTypeName(Expression expression) {
  if (expression is InstanceCreationExpression) {
    return _constructorTypeName(expression);
  }
  if (expression is Identifier) {
    return expression.name;
  }
  if (expression is PrefixedIdentifier) {
    return expression.identifier.name;
  }
  if (expression is ParenthesizedExpression) {
    return _expressionTypeName(expression.expression);
  }
  return '';
}

String? _constructorMemberName(InstanceCreationExpression node) {
  return node.constructorName.name?.name;
}

bool _isTransparentColorLiteral(IntegerLiteral literal) {
  final lexeme = literal.literal.lexeme.toLowerCase();
  if (!lexeme.startsWith('0x')) return false;

  final hex = lexeme.substring(2).replaceAll('_', '');
  return hex.length == 8 && hex.startsWith('00');
}

List<int> _computeLineStarts(String source) {
  final starts = <int>[0];
  for (var index = 0; index < source.length; index += 1) {
    if (source.codeUnitAt(index) == 0x0A) {
      starts.add(index + 1);
    }
  }
  return starts;
}
