import type {Preview} from "@storybook/react-vite";
import {loadStoryFonts} from "@catch/web-ui/testing";
import "@catch/web-config/styles/catch-admin.css";

const preview: Preview = {
  loaders: [() => loadStoryFonts()],
  parameters: {
    a11y: {
      test: "error",
    },
    layout: "fullscreen",
  },
};

export default preview;
