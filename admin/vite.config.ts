import {defineConfig} from "vite";
import react from "@vitejs/plugin-react";
import {applyBrandText} from "@catch/brand";
import {createCatchReactViteConfig} from "../packages/web-config/vite-react.js";

export default defineConfig(
  createCatchReactViteConfig({
    manifest: true,
    plugins: [
      react(),
      // index.html writes {{brand.adminName}}; resolve it from the brand record.
      {name: "catch-admin-brand-html", transformIndexHtml: (html: string) => applyBrandText(html)},
    ],
  })
);
