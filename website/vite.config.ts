import {defineConfig} from "vite";
import react from "@vitejs/plugin-react";
import {fileURLToPath} from "node:url";
import {createCatchReactViteConfig} from "../packages/web-config/vite-react.js";

/** For Storybook and the unit tests; Next builds and serves the site. */
export default defineConfig({
  ...createCatchReactViteConfig({
    plugins: [react()],
    publicDir: "public",
  }),
  resolve: {
    alias: {
      "next/dynamic": fileURLToPath(new URL("./src/stories/fixtures/nextDynamic.tsx", import.meta.url)),
      "@content": fileURLToPath(new URL("./src/content", import.meta.url)),
    },
  },
});
