// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// Flutter's CatchNotice and CatchErrorState are the reference (blueprint D11).
// These tests read their sources so the web twins keep their tints, geometry,
// copy roles and button sizes.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const notice = read("../../../catch_ui/lib/src/components/catch_notice.dart");
const errorState = read("../../../catch_ui/lib/src/components/catch_error_state.dart");
const stateLayout = read("../../../catch_ui/lib/src/components/catch_state_layout.dart");
const layout = read("../../../catch_tokens/lib/src/semantic/catch_layout.dart");
const buttonTokens = read("../../../catch_tokens/lib/src/components/catch_button_tokens.dart");
const toneDart = read("../../../catch_ui/lib/src/components/catch_notice_tone.dart");
const iconSize = read("../../../catch_tokens/lib/src/primitives/catch_icon_size.dart");
const iconRoles = JSON.parse(read("../../../../design/tokens/catch.icons.json")) as {roles: Record<string, {glyph: string}>};
const tokensCss = read("../../../web-config/generated/catch-tokens.css");
const noticeData = read("../../../catch_ui/lib/src/components/catch_notice_data.dart");
const noticeCss = read("./CatchNotice.module.css");
const noticeTs = read("./CatchNotice.tsx");
const errorCss = read("./CatchErrorState.module.css");
const errorTs = read("./CatchErrorState.tsx");

const kebab = (name: string) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);
// Sizes are pixel literals in CSS; Flutter names them by spacing step.
const spacing = (step: string) => Number(tokensCss.match(new RegExp(`--catch-space-${step}:\\s*([\\d.]+)px`))?.[1]);

// The one table both forms read their colors and default icon from.
const tones = [...toneDart.slice(toneDart.indexOf("enum CatchNoticeTone {"), toneDart.indexOf("neutral;")).matchAll(/^ {2}(\w+),$/gm)].map((match) => match[1]).concat("neutral");
const colors = [["success", "tintMint", "deepMint"], ["warning", "tintYellow", "deepYellow"], ["danger", "tintCoral", "deepCoral"], ["neutral", "tile", "ink2"]];

describe("CatchNotice parity", () => {
  it("has Flutter's tones, each with its tint and the deep color of its icon", () => {
    expect(tones).toEqual(["status", "success", "warning", "danger", "event", "neutral"]);
    expect(noticeTs).toContain(`export type CatchNoticeTone = ${tones.map((tone) => `"${tone}"`).join(" | ")};`);
    expect(toneDart).toContain("status || event => (fill: t.tintIndigo, icon: t.deepIndigo, ground: tile)");
    expect(noticeCss).toContain(".notice,\n.inline {\n  --catch-notice-fill: var(--catch-theme-tint-indigo);\n  --catch-notice-icon: var(--catch-theme-deep-indigo);\n}");
    for (const [tone, fill, icon] of colors) {
      expect(toneDart).toContain(`${tone} => (fill: t.${fill}, icon: t.${icon}, ground: tile)`);
      expect(noticeCss).toContain(`.notice[data-tone="${tone}"],\n.inline[data-tone="${tone}"] {\n  --catch-notice-fill: var(--catch-theme-${kebab(fill)});\n  --catch-notice-icon: var(--catch-theme-${kebab(icon)});\n}`);
    }
  });

  it("keeps a neutral message apart from what it sits on: white in a grey box, lighter than the tile at night", () => {
    expect(toneDart).toMatch(/neutral when on == tile => \(\s*fill: t\.nested,\s*icon: t\.ink2,\s*ground: CatchGround\.nested,/);
    expect(noticeCss).toContain('.notice[data-tone="neutral"][data-on^="night"],\n.inline[data-tone="neutral"]:is([data-on="tile"], [data-on="night-tile"]) {\n  --catch-notice-fill: var(--catch-theme-nested);\n}');
    expect(noticeTs).toContain('ground={tone === "neutral" && ground === tile ? "nested" : tile}');
  });

  it("takes the icon of its tone unless the caller names one, in both forms", () => {
    const icons = toneDart.slice(toneDart.indexOf("IconData get icon"));
    const flutterGlyphs: Record<string, string> = {};
    for (const [, names, role] of icons.matchAll(/((?:\w+ \|\| )*\w+) => CatchIcons\.(\w+)/g)) {
      for (const tone of names.split(" || ")) flutterGlyphs[tone] = role;
    }
    expect(flutterGlyphs).toEqual({status: "info", success: "success", warning: "warning", danger: "error", event: "info", neutral: "info"});
    for (const [tone, role] of Object.entries(flutterGlyphs)) {
      expect(noticeTs).toContain(`  ${tone}: "${role}",`);
      expect(iconRoles.roles[role]).toBeTruthy();
    }
    expect(noticeData).toContain("IconData get icon => _icon ?? tone.icon;");
    expect(notice.match(/notice\.icon,/g)).toHaveLength(2);
    expect(noticeTs.match(/icon \?\? <CatchIcon name=\{toneGlyph\[tone\]\} size=\{20\} \/>/g)).toHaveLength(2);
  });

  it("floats: white with a shadow and the largest corners, the tile at night", () => {
    expect(notice).toContain("block: CatchSurfaceBlock.floating,");
    expect(noticeCss).toContain("border-radius: var(--catch-radius-xl);\n  background: var(--catch-theme-ground);\n  box-shadow: var(--catch-elevation-float);");
    expect(noticeCss).toContain('.notice[data-on^="night"] { background: var(--catch-theme-tile); }');
  });

  it("keeps the padding, icon circle, gaps, action size and dismiss target", () => {
    expect(notice).toContain("_floatingInset = EdgeInsets.all(CatchSpacing.s3);");
    expect(notice).toContain("padding: _floatingInset - EdgeInsets.only(bottom: slack),");
    expect(noticeCss).toContain("padding: var(--catch-space-s3);");
    expect(layout).toContain("noticeIconExtent = CatchSpacing.s9");
    expect(noticeCss).toContain(`width: ${spacing("s9")}px;`);
    expect(layout).toContain("noticeTitleMessageGap = CatchSpacing.micro2");
    expect(noticeCss).toContain("gap: var(--catch-space-micro2);");
    expect(notice).toContain("CatchButton.row(label: actionLabel, onPressed: onAction)");
    expect(noticeTs).toContain('size="sm" variant="secondary"');
    expect(notice).toContain("size: CatchSpacing.s12,");
    expect(noticeCss).toContain(`width: ${spacing("s12")}px;`);
    expect(notice).toContain("_titleRole = CatchTextVariant.labelButton;");
    expect(noticeTs).toContain('variant="label-button"');
  });
});

// `_inlineNotice`, Flutter's CatchNotice.inline renderer.
const inline = notice.slice(notice.indexOf("Widget _inlineNotice("));
const inlineCss = noticeCss.slice(noticeCss.indexOf("Flutter CatchNotice.inline"));

describe("CatchNotice.inline parity", () => {
  it("is the inline recipe, its whole box filled with the tone's tint", () => {
    expect(notice).toContain("CatchNotice.inline({");
    expect(noticeTs).toContain('recipe: "inline";');
    expect(inline).toContain("color: tone.fill,");
    expect(inlineCss).toContain("background: var(--catch-notice-fill);");
    expect(inline).toContain("color: tone.icon,");
    expect(inlineCss).toContain("color: var(--catch-notice-icon);");
    expect(inline).toContain("color: t.ink");
    expect(inlineCss).toContain("color: var(--catch-theme-ink);");
  });

  it("keeps the radius, padding, gaps, glyph size and offset", () => {
    expect(inline).toContain("borderRadius: BorderRadius.circular(CatchRadius.md)");
    expect(inlineCss).toContain("border-radius: var(--catch-radius-md);");
    expect(inline).toMatch(/EdgeInsets\.fromLTRB\(\s*CatchSpacing\.s4,\s*CatchSpacing\.s3,\s*CatchSpacing\.s4,/);
    expect(inlineCss).toContain("padding: var(--catch-space-s3) var(--catch-space-s4);");
    expect(inline).toMatch(/crossAxisAlignment: CrossAxisAlignment\.start,\s*spacing: CatchSpacing\.s3,/);
    expect(inlineCss).toContain("align-items: flex-start;\n  gap: var(--catch-space-s3);");
    expect(inline).toContain("padding: const EdgeInsets.only(top: CatchStroke.hairline)");
    expect(inlineCss).toContain("margin-top: var(--catch-stroke-hairline);");
    expect(inline).toContain("size: CatchIconSize.control,");
    expect(iconSize).toContain("control = CatchSpacing.s5");
    expect(inlineCss).toContain(`width: ${spacing("s5")}px;`);
    expect(noticeTs).toContain("size={20}");
    expect(inline).toContain("SizedBox(height: CatchSpacing.micro2)");
    expect(inlineCss).toContain("gap: var(--catch-space-micro2);");
  });

  it("draws every action as the button a row ends in, filled as on a tile", () => {
    expect(inline).toContain("CatchButton.row(");
    expect(inline).toContain("CatchRootScope.dataOn(context, tone.ground)");
    expect(toneDart).toContain("final tile = on.isNight ? CatchGround.nightTile : CatchGround.tile;");
    expect(noticeTs).toContain('const tile = catchGroundIsNight(ground) ? "night-tile" : "tile";');
    expect(noticeTs).toContain('size="sm" status={status} variant="secondary"');
    // The phone keeps the button's clear tap target inside the space around it.
    expect(inline).toContain("SizedBox(height: CatchSpacing.s3 - slack)");
    expect(spacing("micro2") + spacing("micro10")).toBe(spacing("s3"));
    expect(inline).toContain("actions.isEmpty ? CatchSpacing.s3 : CatchSpacing.s4 - slack,");
    expect(spacing("s3") + spacing("s1")).toBe(spacing("s4"));
    expect(inlineCss).toContain("padding: var(--catch-space-micro10) 0 var(--catch-space-s1);");
    expect(buttonTokens).toContain("rowHeight = CatchSpacing.s9");
    expect(noticeCss).toContain(".action,\n.inlineActions {\n  --catch-button-sm-height: 36px;");
    expect(buttonTokens).toContain("rowPaddingX = CatchSpacing.micro14");
    expect(noticeCss).toContain("--catch-button-sm-pad: var(--catch-space-micro14);");
    expect(noticeCss).toContain("--catch-button-sm-size: var(--catch-typography-role-label-action-size);");
  });

  it("keeps the text roles and the danger live region", () => {
    for (const variant of ["titleRow", "bodySmall"]) {
      expect(inline).toContain(`variant: CatchTextVariant.${variant}`);
      expect(noticeTs).toContain(`variant="${kebab(variant)}"`);
    }
    expect(inline).toContain("liveRegion: notice.tone == CatchNoticeTone.danger");
    expect(noticeTs).toContain('aria-live={tone === "danger" ? "polite" : undefined}');
  });
});

describe("CatchErrorState parity", () => {
  it("keeps the circle, spacing, roles, line cap and padding", () => {
    expect(stateLayout).toContain("CatchIconTile.error(icon: icon, iconSize: _glyph)");
    const glyph = Number(stateLayout.match(/_glyph = (\d+);/)?.[1]);
    expect(errorCss).toContain(`[data-recipe="error"] { --catch-icon-tile-glyph: ${glyph}px; }`);
    expect(stateLayout).toContain("spacing: CatchSpacing.s5,");
    expect(errorCss).toContain(".medallion + * { margin-top: var(--catch-space-s5); }");
    expect(stateLayout).toContain("spacing: CatchSpacing.s1,");
    expect(errorCss).toContain(".error > p { margin: var(--catch-space-s1) 0 0; }");
    expect(stateLayout).toContain("variant: CatchTextVariant.titleBar,");
    expect(errorTs).toContain('variant="title-bar"');
    const lines = Number(stateLayout.match(/_messageLines = (\d+);/)?.[1]);
    expect(errorTs).toContain(`maxLines={${lines}}`);
    const width = Number(stateLayout.match(/_maxWidth = (\d+);/)?.[1]);
    expect(errorCss).toContain(`max-width: ${width}px;`);
    expect(stateLayout).toMatch(/spacing: CatchSpacing\.s3,\s+runSpacing: CatchSpacing\.s2,/);
    expect(errorCss).toContain("gap: var(--catch-space-s2) var(--catch-space-s3);");
    expect(errorState).toMatch(/CatchErrorStateMode\.compact\s+\? CatchSpacing\.s4\s+: CatchSpacing\.s5/);
    expect(errorCss).toContain('.error[data-mode="compact"] { padding: var(--catch-space-s4); }');
  });
});
