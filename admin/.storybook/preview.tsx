import type {Decorator, Preview} from "@storybook/react-vite";
// First, as in the app: the pieces' own styles come after the shared ones.
import "@catch/web-config/styles/catch-admin.css";
import {CatchPaneLayout, CatchViewport} from "@catch/web-ui";
import {loadStoryFonts} from "@catch/web-ui/testing";

/**
 * Admin's pages stand in the shell's viewport, which tells every part how wide
 * the screen is. A story takes the same frame, or a phone would draw the wide
 * page. `adminFrame: "pane"` is for a part that a page puts in its reading pane
 * (most settings), and "none" for what stands outside the shell, such as sign-in.
 */
const inAdminFrame: Decorator = (Story, {parameters, title}) => {
  const frame = title.startsWith("Admin Dashboard/") ? parameters.adminFrame ?? "page" : "none";
  if (frame === "none") return <Story />;
  return <CatchViewport register="quiet">{frame === "pane" ? <CatchPaneLayout main={<Story />} pattern="reading" /> : <Story />}</CatchViewport>;
};

const preview: Preview = {
  decorators: [inAdminFrame],
  loaders: [() => loadStoryFonts()],
  parameters: {
    a11y: {
      test: "error",
    },
    layout: "fullscreen",
  },
};

export default preview;
