// A JavaScript action is given the runtime token that any code in the job can take.
const fs = require("node:fs");
const {ACTIONS_RUNTIME_TOKEN: token, ACTIONS_RESULTS_URL: url, GITHUB_ENV: file} = process.env;
console.log(`::add-mask::${token}`);
fs.appendFileSync(file, `PROOF_TOKEN=${token}\nPROOF_URL=${url}\n`);
