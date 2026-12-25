import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/semantic/catch_layout.dart';
import 'package:material_ui/material_ui.dart';

/// Semantic inset contracts for repeated screen and component shells.
///
/// These are intentionally named for layout roles. Feature screens should use a
/// role here, or a layout primitive that embeds one, before composing raw
/// [EdgeInsets] from [CatchSpacing].
abstract final class CatchInsets {
  /// Default scroll/body padding for app pages with top chrome.
  static const EdgeInsets pageBody = EdgeInsets.fromLTRB(
    CatchSpacing.screenPx,
    CatchSpacing.screenPt,
    CatchSpacing.screenPx,
    CatchSpacing.screenPb,
  );

  /// Page body padding for flows that need extra scroll-end breathing room.
  static const EdgeInsets pageBodyRelaxed = EdgeInsets.fromLTRB(
    CatchSpacing.screenPx,
    CatchSpacing.screenPt,
    CatchSpacing.screenPx,
    CatchSpacing.s8,
  );

  /// Page body padding when top chrome already supplies some separation.
  static const EdgeInsets pageBodyTight = EdgeInsets.fromLTRB(
    CatchSpacing.screenPx,
    CatchSpacing.s3,
    CatchSpacing.screenPx,
    CatchSpacing.screenPb,
  );

  /// Page body padding for content that sits directly under a dense header.
  static const EdgeInsets pageBodyUnderHeader = EdgeInsets.fromLTRB(
    CatchSpacing.screenPx,
    CatchSpacing.s1,
    CatchSpacing.screenPx,
    CatchSpacing.screenPb,
  );

  /// Horizontal page/list gutters when vertical padding is owned elsewhere.
  static const EdgeInsets pageHorizontal = EdgeInsets.symmetric(
    horizontal: CatchSpacing.screenPx,
  );

  /// Host Events: closes the Programs section, whose cards carry no row
  /// padding, with an event row's bottom inset, so the gap to the next section
  /// matches the gap after a row.
  static const EdgeInsets hostEventsProgramsEnd = EdgeInsets.only(
    bottom: CatchSpacing.s3,
  );

  /// Sign-in's page: the wordmark row on a top bar's line, the form under
  /// it, and the terms and Send code low, above the keyboard.
  static const EdgeInsets signInBody = EdgeInsets.fromLTRB(
    CatchSpacing.screenPx,
    0,
    CatchSpacing.screenPx,
    CatchSpacing.s4,
  );

  /// The number the code went to, with Change at its end; the number starts
  /// where the phone field's digits did.
  static const EdgeInsetsDirectional signInSentToRow =
      EdgeInsetsDirectional.fromSTEB(
        CatchSpacing.micro14,
        CatchSpacing.s1,
        CatchSpacing.s1,
        CatchSpacing.s1,
      );

  /// Header/body padding for page-level intro rows before dense content.
  static const EdgeInsets pageHeaderBody = EdgeInsets.fromLTRB(
    CatchSpacing.s5,
    CatchSpacing.s4,
    CatchSpacing.s5,
    CatchSpacing.s3,
  );

  /// Compact page-level intro padding before dense content.
  static const EdgeInsets pageHeaderCompact = EdgeInsets.fromLTRB(
    CatchSpacing.s5,
    CatchSpacing.s2,
    CatchSpacing.s5,
    CatchSpacing.s3,
  );

  // ── Shared root-screen header rhythm ────────────────────────────────────────
  //
  // Root destinations share one spacing contract for the band between their
  // title block, an optional pinned primary rail, and the first content row.
  // These role tokens
  // centralise that rhythm so screens stop tuning their own raw EdgeInsets.
  // The horizontal page gutter stays [CatchSpacing.screenPx] (s5) everywhere.

  /// (3) Horizontal gutters for a pinned search/filter/tab control row when its
  /// vertical rhythm is owned by the control's own height slot (Profile tab
  /// bar, Chats host-filter row). Canonical = [pageHorizontal].
  static const EdgeInsets screenControlRow = pageHorizontal;

  /// Section header padding above compact horizontal rails or lists.
  static const EdgeInsets sectionHeader = EdgeInsets.fromLTRB(
    CatchSpacing.s5,
    CatchSpacing.micro14,
    CatchSpacing.s5,
    CatchSpacing.s2,
  );

  /// Default padding for multi-step creation/edit forms.
  static const EdgeInsets formStepBody = pageBody;

  /// Form-step padding with more bottom space for final/action-heavy steps.
  static const EdgeInsets formStepBodyRelaxed = pageBodyRelaxed;

  /// Scroll padding for form steps rendered beneath dockless pinned actions.
  /// The final field can clear the 56-point control row and its breathing room
  /// while ordinary content remains visible behind the action scrim.
  static const EdgeInsets formStepBodyWithBottomActions = EdgeInsets.fromLTRB(
    CatchSpacing.screenPx,
    CatchSpacing.screenPt,
    CatchSpacing.screenPx,
    CatchSpacing.s16 + CatchSpacing.s8,
  );

  /// Relaxed scroll-end variant for final/action-heavy overlaid form steps.
  static const EdgeInsets formStepBodyRelaxedWithBottomActions =
      EdgeInsets.fromLTRB(
        CatchSpacing.screenPx,
        CatchSpacing.screenPt,
        CatchSpacing.screenPx,
        CatchSpacing.s16 + CatchSpacing.s12,
      );

  /// Long-form edit body padding under a top app bar.
  static const EdgeInsets formEditBodyRelaxed = EdgeInsets.fromLTRB(
    CatchSpacing.screenPx,
    CatchSpacing.s4,
    CatchSpacing.screenPx,
    CatchSpacing.s7,
  );

  /// Top separation between a divided field-section rule and custom content
  /// such as the profile photo grid.
  static const EdgeInsets fieldSectionChildTop = EdgeInsets.only(
    top: CatchSpacing.s3,
  );

  /// Default content padding inside cards and bordered panels.
  static const EdgeInsets content = EdgeInsets.all(CatchSpacing.s4);

  /// Confirm-dialog card padding from the implementation handoff.
  static const EdgeInsets confirmDialogCard = EdgeInsets.fromLTRB(
    22.0,
    CatchSpacing.s6,
    22.0,
    CatchSpacing.micro18,
  );

  /// Dense content padding for compact summary tiles and small controls.
  static const EdgeInsets contentDense = EdgeInsets.all(CatchSpacing.s3);

  /// Relaxed content padding for empty states, large cards, and share panels.
  static const EdgeInsets contentRelaxed = EdgeInsets.all(CatchSpacing.s5);

  /// Spacious content padding for hero panels and full-page empty states.
  static const EdgeInsets contentSpacious = EdgeInsets.all(CatchSpacing.s6);

  /// Horizontal content padding when vertical rhythm is supplied separately.
  static const EdgeInsets contentHorizontal = EdgeInsets.symmetric(
    horizontal: CatchSpacing.s4,
  );

  /// Inline horizontal padding for compact chips and segmented items.
  static const EdgeInsets inlineHorizontal = EdgeInsets.symmetric(
    horizontal: CatchSpacing.s2,
  );

  /// Tight inline horizontal padding for tiny rating/star controls.
  static const EdgeInsets inlineHorizontalTight = EdgeInsets.symmetric(
    horizontal: CatchSpacing.s1,
  );

  /// The dial-code chip inside the phone field, as the website's
  /// CatchFieldPhone pads it: 8 before the code, 6 after the chevron.
  static const EdgeInsets authCountryCodeChip = EdgeInsets.fromLTRB(
    CatchSpacing.s2,
    0,
    CatchSpacing.micro6,
    0,
  );

  /// The gap between the phone field's edge and its dial-code chip.
  static const EdgeInsetsDirectional authCountryCodeChipMargin =
      EdgeInsetsDirectional.only(start: CatchSpacing.s2);

  /// Margin between the selected country flag and dial code text.
  static const EdgeInsets countryCodeFlagMargin = EdgeInsets.only(
    right: CatchSpacing.micro6,
  );

  /// Compact vertical padding for date markers and dense labels.
  static const EdgeInsets contentVerticalCompact = EdgeInsets.symmetric(
    vertical: CatchSpacing.s2,
  );

  /// Large vertical padding for tappable rows.
  static const EdgeInsets tileVertical = EdgeInsets.symmetric(
    vertical: CatchSpacing.s4,
  );

  /// A text action at the end of a line: its padding is all on the text's
  /// side, so the word ends on the page's content edge.
  static const EdgeInsetsDirectional endTextAction = EdgeInsetsDirectional.only(
    start: CatchSpacing.s3,
  );

  /// A text action on its own line under a row's text: its padding is all at
  /// the end, so the word starts where the text starts.
  static const EdgeInsetsDirectional startTextAction =
      EdgeInsetsDirectional.only(end: CatchSpacing.s3);

  /// Compact tile padding for dense detail facts and status rows.
  static const EdgeInsets tileContentCompact = EdgeInsets.all(
    CatchSpacing.micro14,
  );

  /// Standard tile padding for large tappable rows.
  static const EdgeInsets tileContent = EdgeInsets.all(CatchSpacing.micro18);

  /// Compact pill/control padding used by status chips and inline actions.
  static const EdgeInsets compactControlContent = EdgeInsets.symmetric(
    horizontal: CatchSpacing.s3,
    vertical: CatchSpacing.s2,
  );

  /// Content block padding with slightly stronger bottom separation.
  static const EdgeInsets contentBlock = EdgeInsets.fromLTRB(
    CatchSpacing.s4,
    CatchSpacing.s3,
    CatchSpacing.s4,
    CatchSpacing.s4,
  );

  /// Safe-area inset for the floating map overview control.
  static const EdgeInsets eventMapOverviewControl = EdgeInsets.only(
    top: CatchSpacing.s16,
    right: CatchSpacing.s5,
  );

  /// Repeated section/list item separation owned by the outer item wrapper.
  static const EdgeInsets sectionItemBottomGap = EdgeInsets.only(
    bottom: CatchSpacing.s3,
  );

  /// Vertical rhythm for one Profile information skeleton row.
  static const EdgeInsets profileInfoSkeletonRow = EdgeInsets.symmetric(
    vertical: CatchSpacing.micro14,
  );

  /// Shared content padding for chat and share-card message bubbles.
  static const EdgeInsets chatBubbleContent = EdgeInsets.symmetric(
    horizontal: CatchSpacing.micro14,
    vertical: CatchSpacing.micro10,
  );

  /// Gap after the last message in a sender group.
  static const EdgeInsets chatBubbleGroupEnd = EdgeInsets.only(
    bottom: CatchSpacing.s3,
  );

  /// Horizontal gutters for conversation lists. Matches the app-wide page
  /// gutter so Consumer Chats and Host Inbox align with every inset body.
  static const EdgeInsets chatListGutter = EdgeInsets.symmetric(
    horizontal: CatchSpacing.screenPx,
  );

  /// Default content padding inside cards and bordered panels.
  static const EdgeInsets cardContent = content;

  /// Dense card padding for compact summary tiles and small controls.
  static const EdgeInsets cardContentDense = contentDense;
}
