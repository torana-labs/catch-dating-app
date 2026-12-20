part of 'catch_ui_rules.dart';

// The exact files a rule treats as the owner of what it otherwise forbids,
// and the arguments that set no typography. Each set names whole files by
// path suffix; tool/check_catch_ui_lints.sh fails when one no longer exists.

// Widgetbook's type specimen shows every CatchTextStyles role by name, the
// low-level ones included, so a reader can compare the scale. It is the one
// caller that names a role to show it rather than to set copy in it.
const _typographySpecimenPaths = <String>{
  '/widgetbook/lib/foundation/specimens/typography.dart',
};

// Widgetbook's contract pages for the system Section, the unnamed constructor
// the D24 roots use. They show that constructor, so it is theirs to call.
const _systemSectionContractPaths = <String>{
  '/widgetbook/lib/primitives/contracts/list_section.dart',
  '/widgetbook/lib/primitives/contracts/baseline_overhang.dart',
};

// The files that resolve a font's identity: CatchText's role resolver and the
// wordmark. They are where CatchFonts and letter spacing are applied.
const _typographyOwnerPaths = <String>{
  '/packages/catch_ui/lib/src/primitives/catch_text_variant.dart',
  '/packages/catch_ui/lib/src/primitives/catch_wordmark.dart',
};

const _generatedCatchUiSourcePaths = <String>{
  '/packages/catch_ui/lib/src/brand/catch_brand_reel_outlines.dart',
};

// The only TextStyle arguments a library component may hand its descendants
// itself: ink and line leading, which set no typography.
const _inkOnlyTextStyleArguments = <String>{'color', 'leadingDistribution'};
