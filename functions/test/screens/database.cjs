"use strict";

// Stands in for firestore.googleapis.com, so a page that reads the database
// itself reads the practice records, under the real rules, with its own code
// unchanged. The browser is told to find that address here.

module.exports = {serveDatabase};

const {execFileSync} = require("node:child_process");
const fs = require("node:fs");
const http = require("node:http");
const https = require("node:https");
const os = require("node:os");
const path = require("node:path");

/** A certificate for this run alone; only a browser told to accept it does. */
function certificate() {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), "practice-database-"));
  const [key, cert] = ["key.pem", "cert.pem"].map((name) => path.join(folder, name));
  execFileSync("openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=firestore.googleapis.com", "-keyout", key, "-out", cert], {stdio: "ignore"});
  const pair = {key: fs.readFileSync(key), cert: fs.readFileSync(cert)};
  fs.rmSync(folder, {recursive: true});
  return pair;
}

/** @return {Promise<{browserArgs: string[], close: Function}>} */
async function serveDatabase() {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(":");
  const server = https.createServer(certificate(), (request, response) => {
    const onward = http.request({host, port, method: request.method, path: request.url, headers: {...request.headers, host: `${host}:${port}`}}, (answer) => {
      response.writeHead(answer.statusCode, answer.headers);
      answer.pipe(response);
    });
    onward.on("error", () => response.destroy());
    response.on("close", () => onward.destroy());
    request.pipe(onward);
  });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  return {browserArgs: [`--host-resolver-rules=MAP firestore.googleapis.com:443 127.0.0.1:${server.address().port}`],
    close: () => {
      server.close();
      server.closeAllConnections();
    }};
}
