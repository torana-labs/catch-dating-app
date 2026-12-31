import {reportingOptions, tokenRules} from "@catch/web-config/stylelint";

/**
 * Website CSS takes every colour, length, type, timing, shadow and stacking
 * value from the generated Catch tokens
 * (packages/web-config/generated/catch-tokens.css); `color-mix()` over token
 * colours is allowed.
 */
export default {
  ...reportingOptions,
  rules: tokenRules,
};
