"use client";
import {CatchPictureProvider, type CatchPictureSources} from "@catch/web-ui";
import type {ReactNode} from "react";
import {pictureSrcSet, type SizedPictures} from "./pictureSizes";

declare global {
  interface ImportMetaEnv {
    /** The smaller copies of the site's pictures a Next build made. */
    readonly SIZED_PICTURES?: SizedPictures;
  }
}

// next.config.mjs fills this in from the copies the build made. Storybook and
// tests have none, so they load each picture as it is.
const sources: CatchPictureSources = (src, width) => pictureSrcSet(import.meta.env.SIZED_PICTURES, src, width);

/** Lets every image widget on a page offer the browser the smaller copies of the site's own pictures. */
export function SitePictures({children}: {children: ReactNode}) {
  return <CatchPictureProvider sources={sources}>{children}</CatchPictureProvider>;
}
