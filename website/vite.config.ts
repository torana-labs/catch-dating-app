import {defineConfig} from "vite";
import react from "@vitejs/plugin-react";
import {fileURLToPath} from "node:url";
import {eventInviteCaptureScript} from "./src/shared/eventInviteCapture.ts";
import {createCatchReactViteConfig} from "../packages/web-config/vite-react.js";

export default defineConfig({
  ...createCatchReactViteConfig({
    plugins: [react(), {
      name: "event-invite-capture",
      transformIndexHtml: () => [{tag: "script", children: eventInviteCaptureScript, injectTo: "head-prepend" as const}],
    }],
    publicDir: "public",
  }),
  resolve: {
    alias: {
      "@content": fileURLToPath(new URL("./src/content", import.meta.url)),
    },
  },
});
