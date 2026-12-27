import {describe, expect, it} from "vitest";
import {linkedVideoOf} from "./linkedVideo";

const youtube = {host: "YouTube", embedSrc: "https://www.youtube-nocookie.com/embed/abcdefghi_1?autoplay=1&rel=0"};

describe("linkedVideoOf", () => {
  it.each([
    "https://www.youtube.com/watch?v=abcdefghi_1&t=30s",
    "https://m.youtube.com/watch?list=PL1&v=abcdefghi_1",
    "https://youtu.be/abcdefghi_1?si=share",
    "https://www.youtube.com/shorts/abcdefghi_1",
    "https://youtube.com/live/abcdefghi_1/",
  ])("plays the video at %s", (url) => expect(linkedVideoOf(url)).toEqual(youtube));

  it.each([
    ["https://vimeo.com/123456789", ""],
    ["https://vimeo.com/123456789/0a1b2c3d4e", "&h=0a1b2c3d4e"],
    ["https://player.vimeo.com/video/123456789?h=0a1b2c3d4e", "&h=0a1b2c3d4e"],
  ])("plays the video at %s", (url, key) => expect(linkedVideoOf(url)).toEqual(
    {host: "Vimeo", embedSrc: `https://player.vimeo.com/video/123456789?autoplay=1&dnt=1${key}`}));

  it.each([
    "https://www.youtube.com/@lanternlaneruns",
    "https://www.youtube.com/playlist?list=PL1",
    "https://www.youtube.com/watch?v=short",
    "https://www.youtube.com/watch?v=abcdefghi_1/../x",
    "https://vimeo.com/lanternlane",
    "https://youtube.com.example.org/watch?v=abcdefghi_1",
    "http://youtu.be/abcdefghi_1",
    "not a link",
  ])("leaves %s a link", (url) => expect(linkedVideoOf(url)).toBeNull());
});
