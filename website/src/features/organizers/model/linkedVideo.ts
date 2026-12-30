/** One YouTube or Vimeo video a link opens, ready to play on the page. */
export interface LinkedVideo {
  host: "YouTube" | "Vimeo";
  /** Loaded only after someone presses play, so it starts at once. */
  embedSrc: string;
}

/**
 * The video [url] opens, or null for anything else, such as a channel. Only
 * the id leaves the link, so a pasted address cannot choose what the page
 * loads. Both hosts are asked not to track the viewer.
 */
export function linkedVideoOf(url: string): LinkedVideo | null {
  let link: URL;
  try {
    link = new URL(url);
  } catch {
    return null;
  }
  if (link.protocol !== "https:") return null;
  const host = link.hostname.replace(/^(?:www|m|music|player)\./u, "");
  const [first = "", second = "", third = ""] = link.pathname.split("/").filter(Boolean);
  if (host === "youtu.be" || host === "youtube.com" || host === "youtube-nocookie.com") {
    const id = host === "youtu.be" ? first :
      first === "watch" ? link.searchParams.get("v") ?? "" :
        ["shorts", "live", "embed"].includes(first) ? second : "";
    return /^[\w-]{11}$/u.test(id) ?
      {host: "YouTube", embedSrc: `https://www.youtube-nocookie.com/embed/${id}?autoplay=1&rel=0`} : null;
  }
  if (host === "vimeo.com") {
    const [id, pathKey] = first === "video" ? [second, third] : [first, second];
    if (!/^\d{6,12}$/u.test(id)) return null;
    // An unlisted video needs the key its link carries.
    const key = pathKey || link.searchParams.get("h") || "";
    return {host: "Vimeo", embedSrc: `https://player.vimeo.com/video/${id}?autoplay=1&dnt=1${
      /^[\da-f]{6,20}$/u.test(key) ? `&h=${key}` : ""}`};
  }
  return null;
}
