import type {Preview} from "@storybook/react-vite";
import {loadStoryFonts, nestedFormsFailure, watchNestedForms} from "@catch/web-ui/testing";
import {createElement} from "react";
import {WebsiteQueryProvider} from "../src/shared/query/queryClient";
import {loadDynamicParts} from "../src/stories/fixtures/nextDynamic";
import "@catch/web-config/styles/catch-web.css";

// Any story that draws a form inside another form fails, in a real browser
// (@catch/web-ui/testing): there the inner form's submit reloads the page.
let watch: ReturnType<typeof watchNestedForms> | null = null;

const preview: Preview = {
  // A story's steps start as soon as it draws, so its next/dynamic parts load first, as Next sends them with the page.
  loaders: [() => loadStoryFonts(), () => loadDynamicParts()],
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
