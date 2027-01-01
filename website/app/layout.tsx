import type {Metadata, Viewport} from "next";
import type {ReactNode} from "react";
import siteIcons from "../src/generated/siteIcons.json" with {type: "json"};
import {ErrorReporting} from "../src/app/next/ErrorReporting";
import {eventInviteCaptureScript} from "../src/shared/eventInviteCapture";
import "@catch/web-config/styles/catch-web.css";

// The two faces the first screen is set in. The stylesheet names them too, but
// a browser reads that only after the page's own files, and text then moves
// when they arrive; these start them with the HTML. Same bytes, same address.
const fonts = [
  new URL("@catch/web-config/fonts/Archivo-Roman-VF.woff2", import.meta.url),
  new URL("@catch/web-config/fonts/Inter-Roman-VF.woff2", import.meta.url),
].map((font) => font.pathname);

// Generated with the app icons by tool/branding/generate_native_brand_assets.dart.
export const metadata: Metadata = {
  icons: {
    icon: siteIcons.icons.filter((icon) => icon.rel === "icon").map(({href, sizes, type}) => ({url: href, sizes, type})),
    apple: siteIcons.icons.filter((icon) => icon.rel === "apple-touch-icon").map(({href, sizes}) => ({url: href, sizes})),
  },
  manifest: siteIcons.manifest,
};

export const viewport: Viewport = {themeColor: siteIcons.themeColor};

export default function RootLayout({children}: {children: ReactNode}) {
  return <html lang="en"><head>{fonts.map((font) => <link as="font" crossOrigin="anonymous" href={font} key={font} rel="preload" type="font/woff2" />)}<script dangerouslySetInnerHTML={{__html: eventInviteCaptureScript}} /></head><body><ErrorReporting />{children}</body></html>;
}
