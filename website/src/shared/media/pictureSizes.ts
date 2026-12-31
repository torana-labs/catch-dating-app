/**
 * The smaller copies of a site picture. tool/marketing/size_website_pictures.mjs
 * writes them when the website is built, and pages name them by the same
 * rule, so neither keeps a list of the other's files.
 */

/** The widths a picture is offered at, in pixels, below its own: a phone screen, a device and a full-width band, at one to three pixels a point. */
const steps = [320, 480, 680, 960, 1440] as const;
/** No copy is wider than this: twice the site's 1200px page. */
const widest = 2400;

/** Folders under /assets/ whose PNG and JPG files get smaller copies. */
export const sizedPictureFolders = ["app-screenshots", "events", "marketing"] as const;

/** The copies of a picture this wide: each step clearly below its width, then its own width. */
export function pictureWidths(width: number): number[] {
  const own = Math.min(width, widest);
  return [...steps.filter((step) => step < own * 0.95), own];
}

/** Whether a page path, such as /assets/marketing/table.jpg, is a picture that gets smaller copies. */
export function isSizedPicture(path: string): boolean {
  return sizedPictureFolders.some((folder) => path.startsWith(`/assets/${folder}/`)) && /\.(?:png|jpg)$/u.test(path);
}

/** Where a picture's copy of one width is served: /assets/sized/marketing/table.jpg.480.webp. */
export function sizedPicturePath(path: string, width: number): string {
  return `/assets/sized/${path.slice("/assets/".length)}.${width}.webp`;
}

/** What the build tells the pages about the copies it made. */
export interface SizedPictures {
  /** Changes when any copy does, so a copy can stay in browsers and on the CDN. */
  version: string;
  /** The width of each picture outside the capture manifest, whose records carry their own. */
  widths: Readonly<Record<string, number>>;
}

/** An img srcSet of a picture's copies, or undefined for a picture without any (a guest's photo, an address elsewhere). */
export function pictureSrcSet(pictures: SizedPictures | undefined, src: string, width?: number): string | undefined {
  if (!pictures || !isSizedPicture(src)) return undefined;
  const own = width ?? pictures.widths[src];
  if (!own) return undefined;
  return pictureWidths(own).map((step) => `${sizedPicturePath(src, step)}?v=${pictures.version} ${step}w`).join(", ");
}
