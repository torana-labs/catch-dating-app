import type {Preview} from "@storybook/react-vite";
import {loadStoryFonts} from "../src/testing";
import "../../web-config/styles/catch-web.css";

const preview: Preview = {
  loaders: [() => loadStoryFonts()],
  parameters: {
    layout: "fullscreen",
  },
};

export default preview;
