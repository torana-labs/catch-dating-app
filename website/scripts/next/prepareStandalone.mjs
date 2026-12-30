import {cp, mkdir, rm} from "node:fs/promises";
import path from "node:path";

/**
 * How a test or a local start runs `server.js` for this machine alone. Next
 * calls every loopback address `localhost`; a server told to listen on
 * `127.0.0.1` takes the proxy's own rewrites for another site and fetches each
 * private page from itself, which answers 500 when that connection fails.
 * IPv4 first keeps the server on 127.0.0.1, where the checks look for it.
 */
export const loopbackServer = {args: ["--dns-result-order=ipv4first"], env: {HOSTNAME: "localhost"}};

/** Package only generated runtime assets; never write into the public source tree. */
export async function prepareStandalone(root) {
  const runtime = path.join(root, ".next/standalone/website");
  await mkdir(path.join(runtime, ".next"), {recursive: true});
  // Repeated packaging must not retain chunks from an earlier build.
  await rm(path.join(runtime, "public"), {recursive: true, force: true});
  await rm(path.join(runtime, ".next/static"), {recursive: true, force: true});
  await cp(path.join(root, "public"), path.join(runtime, "public"), {recursive: true});
  await cp(path.join(root, ".next/static"), path.join(runtime, ".next/static"), {recursive: true});
  return runtime;
}
