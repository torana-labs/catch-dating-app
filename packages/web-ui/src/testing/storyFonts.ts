/**
 * Loads every font the page declares. A story that clicks or scrolls while its
 * text still shows in a fallback font keeps that scroll position when the real
 * font reflows the page, so the same story ends a few pixels off from one run to
 * the next. The stories' previews wait for this before a story renders.
 */
export async function loadStoryFonts(fonts: Iterable<Pick<FontFace, "load">> = document.fonts): Promise<void> {
  await Promise.all([...fonts].map((font) => font.load()));
}
