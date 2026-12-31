import type {Preview} from "@storybook/react-vite";
import {loadStoryFonts, nestedFormsFailure, watchNestedForms} from "@catch/web-ui/testing";
import {createElement} from "react";
import {WebsiteQueryProvider} from "../src/shared/query/queryClient";
import "@catch/web-config/styles/catch-web.css";

// Any story that draws a form inside another form fails, in a real browser
// (@catch/web-ui/testing): there the inner form's submit reloads the page.
let watch: ReturnType<typeof watchNestedForms> | null = null;

const preview: Preview = {
  loaders: [() => loadStoryFonts()],
  beforeEach: () => {
    watch = watchNestedForms(document);
    return () => {watch?.stop(); watch = null;};
  },
  afterEach: () => {
    const problems = watch?.problems() ?? [];
    if (problems.length) throw new Error(nestedFormsFailure(problems));
  },
  decorators: [
    (Story) => createElement(WebsiteQueryProvider, null, createElement(Story)),
  ],
  parameters: {
    a11y: {
      test: "error",
    },
    layout: "fullscreen",
  },
};

export default preview;
