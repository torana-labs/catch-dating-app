const js = require("@eslint/js");
const {FlatCompat} = require("@eslint/eslintrc");

const compat = new FlatCompat({
  baseDirectory: __dirname,
  recommendedConfig: js.configs.recommended,
  allConfig: js.configs.all,
});

function withoutRemovedCoreRules(config) {
  const rules = {...config.rules};
  delete rules["require-jsdoc"];
  delete rules["valid-jsdoc"];

  return {
    ...config,
    rules,
  };
}

module.exports = [
  {
    ignores: [
      "lib/**",
      "generated/**",
      "src/platform/generated/**",
    ],
  },
  ...compat.env({
    es6: true,
    node: true,
  }),
  ...compat
    .extends(
      "eslint:recommended",
      "plugin:import/errors",
      "plugin:import/warnings",
      "plugin:import/typescript",
      "google",
      "plugin:@typescript-eslint/recommended",
    )
    .map(withoutRemovedCoreRules),
  {
    rules: {
      // Long enough for a full call; an import path, URL or message is read
      // as one piece, so its length does not count.
      "max-len": ["error", {
        code: 120,
        tabWidth: 2,
        ignoreUrls: true,
        ignoreStrings: true,
        ignoreTemplateLiterals: true,
        ignorePattern: "^(?:import\\b|export (?:type )?[{*]|\\} from\\b)",
      }],
    },
  },
  {
    files: ["src/**/*.ts"],
    languageOptions: {
      parserOptions: {
        project: ["tsconfig.json"],
        tsconfigRootDir: __dirname,
        sourceType: "module",
      },
    },
    rules: {
      quotes: ["error", "double"],
      "import/no-unresolved": 0,
      indent: ["error", 2],
    },
  },
  {
    // A promise nobody waits for hides its failure, and one tested in an "if"
    // is always true. Tests are left out: their runners await for them.
    files: ["src/**/*.ts"],
    ignores: ["src/**/*.test.ts"],
    rules: {
      "@typescript-eslint/no-floating-promises": "error",
      "@typescript-eslint/no-misused-promises": ["error", {checksVoidReturn: false}],
    },
  },
  {
    // Replay receipts have one document shape and one TTL policy, owned by
    // src/platform/records/commandReceipts.ts (docs/data_contracts.md, "Command
    // receipts"). Production code reads and writes them only through its
    // helpers (commandReceiptRef, readCommandReceipt, writeCommandReceipt,
    // claimCommandReceipt), never by naming the collection or building the
    // document itself.
    files: ["src/**/*.ts"],
    ignores: ["src/**/*.test.ts", "src/platform/records/commandReceipts.ts"],
    rules: {
      "no-restricted-syntax": ["error",
        {
          selector: "Literal[value='commandReceipts']",
          message: "Use the src/platform/records/commandReceipts.ts helpers instead " +
            "of naming the commandReceipts collection.",
        },
        {
          selector: "TemplateElement[value.raw=/(^|\\/)commandReceipts\\//]",
          message: "Use commandReceiptRef instead of building a " +
            "commandReceipts path.",
        },
        {
          selector: "ImportSpecifier[imported.name=/^(COMMAND_RECEIPTS|" +
            "buildCommandReceipt)$/]",
          message: "Write receipts with writeCommandReceipt or " +
            "claimCommandReceipt and address them with commandReceiptRef.",
        },
      ],
    },
  },
  {
    // Messages leave only through src/platform/messaging. A file listed here
    // still sends by itself because another change is editing it; the rule
    // fails once a listed file stops, so the list can only shrink to nothing.
    files: ["src/**/*.ts"],
    ignores: ["src/**/*.test.ts", "src/platform/push/notifications.ts"],
    plugins: {catch: {rules: {"no-direct-message-send": require("./scripts/lint/no-direct-message-send.cjs")}}},
    rules: {
      "catch/no-direct-message-send": ["error", {
        "src/domain/messaging/transactional/channels.ts": "Waits for the message charges change.",
        "src/domain/messaging/catchMessaging/catchSender.ts": "Waits for the message charges change.",
        "src/domain/messaging/catchMessaging/whatsappReplyProvider.ts": "Waits for the message charges change.",
        "src/domain/payments/money/billNotices.ts": "Waits for the message charges change.",
        "src/domain/messaging/organizerMessagingSetup.ts": "Waits for the host connections change.",
      }],
    },
  },
];
