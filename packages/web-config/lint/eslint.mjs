import parser from "@typescript-eslint/parser";
import typescript from "@typescript-eslint/eslint-plugin";
import react from "eslint-plugin-react";
import reactHooks from "eslint-plugin-react-hooks";

// D17: table and image families wait for their styled library components.
const forbiddenElements = [
  "div", "span", "p", "h1", "h2", "h3", "h4", "h5", "h6", "section",
  "article", "header", "footer", "nav", "main", "aside", "ul", "ol", "li",
  "button", "input", "select", "textarea", "label", "a", "form", "strong", "small",
];
const drawingProps = ["className", "style"];
const productionRules = {
  "react/forbid-elements": ["error", {forbid: forbiddenElements}],
  "react/forbid-dom-props": ["error", {forbid: drawingProps.map((propName) => ({
    propName, disallowedFor: forbiddenElements,
  }))}],
  "react/forbid-component-props": ["error", {forbid: drawingProps}],
};
const examples = ["src/**/*.test.{js,jsx,ts,tsx}", "src/**/*.stories.{js,jsx,ts,tsx}"];

const all = ["src/**/*.{js,jsx,ts,tsx}"];

/**
 * Every rule here is refused outright: inline disables are off, and
 * tool/web/check_react_ui.mjs refuses an eslint-suppressions.json. A file a
 * rule cannot fit is scoped in its app's eslint.config.mjs, with the reason.
 *
 * Mistakes the compiler accepts and a reader misses: a hook that runs only
 * sometimes, an effect or callback that keeps an old value, a promise nobody
 * waits for, a new status no switch handles. Every React surface uses these.
 */
export const correctness = [
  {ignores: ["src/**/generated/**"]},
  {linterOptions: {noInlineConfig: true, reportUnusedDisableDirectives: "error"}},
  {
    files: all,
    languageOptions: {parser, parserOptions: {ecmaFeatures: {jsx: true}}},
  },
  {
    files: all,
    ignores: examples,
    plugins: {"react-hooks": reactHooks},
    rules: {
      "react-hooks/rules-of-hooks": "error",
      "react-hooks/exhaustive-deps": "error",
      "react-hooks/immutability": "error",
    },
  },
  {
    files: ["src/**/*.{ts,tsx}"],
    ignores: examples,
    plugins: {"@typescript-eslint": typescript},
    languageOptions: {parser, parserOptions: {projectService: true}},
    rules: {
      "@typescript-eslint/await-thenable": "error",
      "@typescript-eslint/no-floating-promises": "error",
      "@typescript-eslint/no-misused-promises": ["error", {checksVoidReturn: false}],
      "@typescript-eslint/switch-exhaustiveness-check": ["error", {considerDefaultExhaustiveForUnions: true}],
    },
  },
];

const dates = "Write it with @catch/web-data/dates, which writes a date as the apps do and takes a time zone.";

/**
 * One way to write a date (rule R12 in docs/ui_rules.md). Browsers and servers
 * write the same date with different commas, spaces and month names, so no
 * screen asks them to. An app adds this block to its own eslint.config.mjs.
 */
export const oneWayToWriteDates = {
  files: all,
  rules: {"no-restricted-syntax": ["error",
    {selector: "MemberExpression[object.name='Intl'][property.name=/^(DateTimeFormat|RelativeTimeFormat)$/]", message: dates},
    {selector: "MemberExpression[property.name=/^toLocale(Date|Time)String$/]", message: dates},
    // Numbers keep toLocaleString; a date is told by how it was made or by what it is asked for.
    {selector: "CallExpression[callee.property.name='toLocaleString'][callee.object.type='NewExpression'][callee.object.callee.name='Date']", message: dates},
    {selector: "CallExpression[callee.property.name='toLocaleString'] > ObjectExpression > Property[key.name=/^(dateStyle|timeStyle|weekday|year|month|day|hour|minute|timeZone)$/]", message: dates},
  ]},
};

export default [
  ...correctness,
  {
    files: all,
    plugins: {react},
  },
  {
    files: all,
    ignores: examples,
    rules: productionRules,
  },
  {
    // Firebase sends an empty field as null, which the Functions refuse.
    files: all,
    ignores: [...examples, "src/shared/api/httpsCallable.ts"],
    rules: {"no-restricted-imports": ["error", {paths: [{
      name: "firebase/functions", importNames: ["httpsCallable"],
      message: "Use the surface's own caller, which leaves out empty fields.",
    }]}]},
  },
  {
    // Keep the old story/test control and class-name guards without adding
    // demonstration-only text/layout nodes to the production markup measure.
    files: examples,
    ignores: ["src/shared/ui/**", "src/shared/site/**"],
    rules: {
      "react/forbid-elements": ["error", {forbid: ["a", "button", "input", "select", "textarea"]}],
      "react/forbid-dom-props": ["error", {forbid: ["className"]}],
      "react/forbid-component-props": ["error", {forbid: ["className"]}],
    },
  },
];
