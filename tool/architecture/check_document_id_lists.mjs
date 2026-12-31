#!/usr/bin/env node
// Firestore checks a query that names ids against every document it names, so
// one missing or hidden record refuses the whole list. App code reads such a
// list one document at a time, with watchDocumentsOneByOne.
//
// Times cross the wire in one shape. Code that spelled it by hand got it wrong
// and lost the time, so only firestore_converters.dart may.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {screenSourceRoots} from "../lib/flutter_source_roots.mjs";
import {fromRepo} from "../lib/repo_paths.mjs";

const byId = /\bFieldPath\.documentId\s*,\s*whereIn\s*:/gu;

/** The lines of one file that ask for a list by document id. */
export function documentIdLists(source) {
  const code = source.replace(/^\s*\/\/.*$/gmu, "");
  return [...code.matchAll(byId)].map(({index}) => code.slice(0, index).split("\n").length);
}

const converters = "firebase/firestore_converters.dart";

/** The lines of one file that spell out how a time crosses the wire. */
export function handWrittenTimes(source) {
  return source.split("\n").flatMap((line, at) => /^\s*\/\//u.test(line) || !/['"]_?(?:nano)?seconds['"]\s*[:\]]/u.test(line) ? [] : [at + 1]);
}

export const scanDocumentIdLists = (root) => scan(root, documentIdLists);
export const scanHandWrittenTimes = (root) => scan(root, handWrittenTimes)
  .filter((place) => !place.includes(converters));

function scan(root, find) {
  return screenSourceRoots(root).flatMap((folder) =>
    fs.readdirSync(path.join(root, folder), {recursive: true, encoding: "utf8"})
      .filter((file) => file.endsWith(".dart") && !/\.(?:g|freezed)\.dart$/u.test(file))
      .flatMap((file) => find(fs.readFileSync(path.join(root, folder, file), "utf8"))
        .map((line) => `${folder}/${file.split(path.sep).join("/")}:${line}`)));
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const found = scanDocumentIdLists(fromRepo());
  if (found.length) {
    console.error(["Lists asked for by document id: one missing or hidden record refuses the whole list.",
      "Read them with watchDocumentsOneByOne (packages/platform/lib/firebase/watch_documents.dart):",
      ...found.map((place) => `- ${place}`)].join("\n"));
    process.exit(1);
  }
  const times = scanHandWrittenTimes(fromRepo());
  if (times.length) {
    console.error(["Times written by hand in the shape they cross the wire in:",
      "Use the readers and writers in packages/platform/lib/firebase/firestore_converters.dart:",
      ...times.map((place) => `- ${place}`)].join("\n"));
    process.exit(1);
  }
  console.log("No list is asked for by document id, and no time is written by hand.");
}
