import {reportingOptions, tokenRules} from "@catch/web-config/stylelint";

/**
 * Admin CSS takes every colour, length, type, timing, shadow and stacking
 * value from the generated Catch tokens.
 */
export default {
  ...reportingOptions,
  rules: tokenRules,
};
