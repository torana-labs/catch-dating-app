import preset from "@catch/web-config/eslint";

export default [
  ...preset,
  {
    // next/og draws this markup to a PNG on the server. No browser reads it and
    // satori knows only plain elements with inline styles, so a library
    // component could not render here.
    files: ["src/server/generatedPreviewCardImage.tsx"],
    rules: {"react/forbid-elements": "off", "react/forbid-dom-props": "off"},
  },
];
