/**
 * The Website v2 palette, grounds and activity formats in
 * design/tokens/catch.tokens.json, named for the token specimen and its tests.
 * palette.test.ts pins every list here to the generated CSS, so a token added
 * or renamed there fails the web-ui tests until it appears here too.
 */
export const paletteAccents = ["coral", "pink", "yellow", "mint", "indigo", "magenta"] as const;
export type PaletteAccent = (typeof paletteAccents)[number];

export const paletteNeutrals = [
  "ink",
  "inkSecondary",
  "paper",
  "white",
  "black",
  "nightSurface",
  "nightInk",
  "nightSecondary",
  "nightTertiary",
  "inkGround",
] as const;

/**
 * The page colours the product pages added (17 Nov 2026): sky, between mint
 * and indigo, and a soft tint of each accent and of sky for secondary tiles.
 * They are grounds only, never text accents, so they have no deep shade.
 */
export const pageGrounds = ["sky", "coralSoft", "pinkSoft", "yellowSoft", "mintSoft", "indigoSoft", "magentaSoft", "skySoft"] as const;
export type PageGround = (typeof pageGrounds)[number];
/** The soft tints: secondary tiles only, never a band. */
export const softGrounds = ["coralSoft", "pinkSoft", "yellowSoft", "mintSoft", "indigoSoft", "magentaSoft", "skySoft"] as const satisfies readonly PageGround[];

/** Every palette colour, in token order: the neutrals, each accent with its deep and ink, then sky with its ink and the soft tints. */
export const paletteColors = [
  ...paletteNeutrals,
  ...paletteAccents.flatMap((accent) => [accent, `${accent}Deep`, `${accent}Ink`] as const),
  "sky",
  "skyInk",
  ...softGrounds,
] as const;
export type PaletteColor = (typeof paletteColors)[number];

/** The grounds the apps share: Flutter's palette grounds, and the avatar's monogram grounds. */
export const grounds = ["white", "paper", "ink", ...paletteAccents] as const;
export type SharedGround = (typeof grounds)[number];
/** Every Website v2 ground, in token order: the shared grounds, then the page grounds. */
export const websiteGrounds = [...grounds, ...pageGrounds] as const;
export type Ground = (typeof websiteGrounds)[number];
export const groundRoles = ["fill", "ink", "inkSecondary"] as const;
export type GroundRole = (typeof groundRoles)[number];

/** Activity formats and the accent each takes. singlesMixer has no format. */
export const formatAccents = {
  run: "coral",
  dinner: "pink",
  games: "yellow",
  courts: "mint",
  nightsOut: "magenta",
} as const satisfies Record<string, PaletteAccent>;
export type Format = keyof typeof formatAccents;
export const formatRoles = ["accent", "deep", "ink", "inkSecondary"] as const;

/** The activity kinds each format covers; kinds not listed have no v2 format yet. */
export const formatActivityKinds: Readonly<Record<Format, readonly string[]>> = {
  run: ["socialRun", "running"],
  dinner: ["dinner"],
  games: ["pubQuiz"],
  courts: ["pickleball", "padel", "tennis", "badminton"],
  nightsOut: ["barCrawl"],
};

/** The format an activity kind belongs to, or null when it has no v2 format yet. */
export function catchFormatOf(activityKind: string): Format | null {
  return (Object.keys(formatActivityKinds) as Format[])
    .find((name) => formatActivityKinds[name].includes(activityKind)) ?? null;
}

/** The accent of the format an activity kind belongs to, or null when it has no v2 format yet. */
export function catchFormatAccentOf(activityKind: string): PaletteAccent | null {
  const format = catchFormatOf(activityKind);
  return format ? formatAccents[format] : null;
}

const kebab = (name: string) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);

/** @internal The colour tests read each token by it. */
export const paletteVar = (color: PaletteColor) => `--catch-palette-${kebab(color)}`;
/** @internal The colour tests read each ground by it. */
export const groundVar = (ground: Ground, role: GroundRole) => `--catch-ground-${kebab(ground)}-${kebab(role)}`;
/** @internal The colour tests read each format by it. */
export const formatVar = (format: Format, role: (typeof formatRoles)[number]) =>
  `--catch-format-${kebab(format)}-${kebab(role)}`;

/**
 * The palette colours each ground is meant to carry as text. Every pair must
 * clear the WCAG AA floor for body text (--catch-accessibility-minimum-text-contrast).
 * @internal The contrast tests check every pair it names.
 */
export function groundTextColors(ground: Ground): readonly PaletteColor[] {
  switch (ground) {
    case "white":
    case "paper":
      return ["ink", "inkSecondary", ...paletteAccents.map((accent) => `${accent}Deep` as const)];
    case "ink":
      return ["nightInk", "nightSecondary", "nightTertiary", ...paletteAccents];
    case "coralSoft":
    case "pinkSoft":
    case "yellowSoft":
    case "mintSoft":
    case "indigoSoft":
    case "magentaSoft":
    case "skySoft":
      return ["ink", "inkSecondary"];
    default:
      return ["ink", `${ground}Ink`];
  }
}

/**
 * Text on the night surface, which sits on the ink ground.
 * @internal The contrast tests check each of these colours.
 */
export const nightSurfaceTextColors: readonly PaletteColor[] = ["nightInk", "nightSecondary", ...paletteAccents];

function relativeLuminance(hex: string) {
  const value = Number.parseInt(hex.replace("#", ""), 16);
  const channel = (shift: number) => {
    const srgb = ((value >> shift) & 0xff) / 255;
    return srgb <= 0.04045 ? srgb / 12.92 : ((srgb + 0.055) / 1.055) ** 2.4;
  };
  return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0);
}

/**
 * WCAG 2 contrast ratio of two opaque #RRGGBB colours.
 * @internal The contrast tests measure every text colour with it.
 */
export function contrastRatio(first: string, second: string) {
  const [lighter, darker] = [relativeLuminance(first), relativeLuminance(second)].sort((a, b) => b - a);
  return (lighter + 0.05) / (darker + 0.05);
}
