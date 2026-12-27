import {useQuery} from "@tanstack/react-query";
import {useEffect, useMemo, useRef, useState} from "react";
import {forecastSalesImport, previewSalesImport} from "../api/salesRepository";
import type {SalesImportPacket, SalesImportResult} from "../model/salesTypes";
import {errorText} from "../../../shared/errors/errorText";
import {parseSalesCsv, salesImportPacket, type SalesCsvMapping} from "../model/salesCsv";
import {matchSalesImportColumns, noSalesColumns} from "../model/salesImportColumns";
import {salesImportName, salesImportSourceId} from "../model/salesImports";

export const salesImportBatchSize = 25;

// Columns a new host can be reached through. A city alone identifies nobody.
const contactColumns = ["instagram", "website", "email", "phone", "contact"] as const;

/** True when a row has what a new host is made from: a way to reach it, and a city. */
const couldBeNewHost = (row: SalesImportPacket["rows"][number]) =>
  !!row.identity?.city && contactColumns.some((key) => row.identity?.[key]);

const addUp = (results: readonly SalesImportResult[]): Record<string, number> => {
  const total: Record<string, number> = {};
  for (const {counts} of results) for (const [key, value] of Object.entries(counts)) total[key] = (total[key] ?? 0) + value;
  return total;
};

/** The CSV review sheet: one file, its column choices, and a server preview of the batch on show. */
export function useSalesImportSheetController({applyImport}: {
  applyImport: (packet: SalesImportPacket, previewHash: string) => Promise<SalesImportResult | null>;
}) {
  const [rows, setRows] = useState<string[][]>([]);
  const [fileName, setFileName] = useState("");
  const [name, setName] = useState("");
  const [contentHash, setContentHash] = useState("");
  const [mapping, setMapping] = useState<SalesCsvMapping>(noSalesColumns);
  const [batch, setBatch] = useState(0);
  const [results, setResults] = useState<ReadonlyMap<number, SalesImportResult>>(new Map());
  const [lastApplied, setLastApplied] = useState<number | null>(null);
  const [reviewed, setReviewed] = useState(false);
  const [fileError, setFileError] = useState("");
  const [showAllRows, setShowAllRows] = useState(false);
  // Null until a person chooses: a file with contact details adds new hosts.
  const [createChoice, setCreateChoice] = useState<boolean | null>(null);
  const [forecastSourceId, setForecastSourceId] = useState("");
  const latestFile = useRef(0);

  const rowCount = Math.max(0, rows.length - 1);
  const batchCount = Math.ceil(rowCount / salesImportBatchSize);
  const sourceId = salesImportSourceId(name);
  const applied = useMemo(() => [...results.keys()], [results]);
  const batchApplied = results.has(batch);
  const headers = useMemo(() => rows[0] ?? [], [rows]);
  const matched = useMemo(() => matchSalesImportColumns(headers), [headers]);
  const canCreate = contactColumns.some((key) => (mapping[key] ?? -1) >= 0);
  const createMissing = canCreate && (createChoice ?? true);

  const chooseFile = async (file: File | null) => {
    latestFile.current += 1;
    const version = latestFile.current;
    setRows([]); setResults(new Map()); setLastApplied(null); setCreateChoice(null); setFileError(""); setFileName(""); setContentHash(""); setBatch(0); setReviewed(false);
    if (!file) return;
    if (file.size > 1024 * 1024) {
      setFileError("CSV must be at most 1 MB. Split this file into smaller uploads.");
      return;
    }
    try {
      const parsed = parseSalesCsv(await file.text());
      const bytes = await crypto.subtle.digest("SHA-256", await file.arrayBuffer());
      const hash = Array.from(new Uint8Array(bytes), (part) => part.toString(16).padStart(2, "0")).join("");
      if (version !== latestFile.current) return;
      setRows(parsed); setFileName(file.name); setContentHash(hash); setMapping(matchSalesImportColumns(parsed[0]).mapping);
      setName((current) => current || salesImportName(file.name.replace(/\.[^.]+$/u, "")));
    } catch (cause) {
      if (version === latestFile.current) setFileError(errorText(cause, "This file could not be read. Choose it again."));
    }
  };

  // A blank host name stops the batch before the server sees it.
  const {packet, packetError} = useMemo((): {packet: SalesImportPacket | null; packetError: string} => {
    if (!rows.length || batchApplied) return {packet: null, packetError: ""};
    if (mapping.name < 0) return {packet: null, packetError: ""};
    if (!sourceId) return {packet: null, packetError: "Give this import a name."};
    try {
      return {packet: salesImportPacket(rows, mapping, sourceId, contentHash, batch, {createMissing}), packetError: ""};
    } catch (cause) {
      return {packet: null, packetError: errorText(cause, "This batch could not be prepared. Check the chosen columns.")};
    }
  }, [batch, batchApplied, contentHash, createMissing, mapping, rows, sourceId]);

  // The whole file, read once before anything is applied. One batch's preview
  // can't see that a later row matches a host an earlier batch will add.
  useEffect(() => {
    const timer = setTimeout(() => setForecastSourceId(sourceId), 400);
    return () => clearTimeout(timer);
  }, [sourceId]);
  const {file, fileProblem} = useMemo((): {file: SalesImportPacket["rows"]; fileProblem: string} => {
    if (!rows.length || mapping.name < 0) return {file: [], fileProblem: ""};
    try {
      return {file: Array.from({length: batchCount}, (_, index) =>
        salesImportPacket(rows, mapping, "file", contentHash, index).rows).flat(), fileProblem: ""};
    } catch (cause) {
      return {file: [], fileProblem: errorText(cause, "The file could not be prepared. Check the chosen columns.")};
    }
  }, [batchCount, contentHash, mapping, rows]);
  const forecast = useQuery({
    enabled: batchCount > 1 && file.length > 0 && forecastSourceId === sourceId && !!sourceId && !results.size,
    gcTime: 0,
    staleTime: Infinity,
    queryKey: ["sales-import-forecast", contentHash, forecastSourceId, mapping, createMissing],
    queryFn: () => forecastSalesImport({sourceId: forecastSourceId, contentHash, createMissing,
      rows: file.map(({sourceRowId, organizerId, name: host, identity}) =>
        ({sourceRowId, organizerId, name: host, ...(identity ? {identity} : {})}))}),
    retry: false,
  });

  const preview = useQuery({
    enabled: packet !== null,
    gcTime: 0,
    // An applied batch can change what the next one matches, so each one is read again.
    queryKey: ["sales-import-preview", contentHash, sourceId, mapping, batch, createMissing, results.size],
    queryFn: () => previewSalesImport(packet as SalesImportPacket),
    retry: false,
  });

  // Anything that changes what would be applied needs reviewing again.
  const previewHash = preview.data?.previewHash;
  useEffect(() => setReviewed(false), [previewHash, batch]);

  const apply = async () => {
    if (!packet || !preview.data || !reviewed) return;
    const result = await applyImport(packet, preview.data.previewHash);
    if (result) {
      const done = new Map(results).set(batch, result);
      setResults(done);
      setLastApplied(batch);
      const next = Array.from({length: batchCount}, (_, index) => index).find((index) => !done.has(index));
      if (next !== undefined) setBatch(next);
    } else {
      // A failed attempt may have committed remotely, so read the batch again before retrying.
      setReviewed(false);
      void preview.refetch();
    }
  };

  // Rows that would be new hosts if adding them were on: one message, not one per row.
  const skippedForChoice = createMissing || !preview.data ? 0 : (() => {
    const outcomes = new Map((forecast.data ?? preview.data).rows.map((row) => [row.sourceRowId, row.reason]));
    return file.filter((row) => outcomes.get(row.sourceRowId) === "identity_unresolved" && couldBeNewHost(row)).length;
  })();
  const all = [...results.values()];

  return {
    headers, matched, nameOf: (sourceRowId: string) => file.find((row) => row.sourceRowId === sourceRowId)?.name,
    forecast, fileProblem, skippedForChoice, canCreate,
    results, lastApplied,
    finished: batchCount > 0 && results.size === batchCount ? {counts: addUp(all), rows: all.flatMap((result) => result.rows)} : null,
    fileName, fileError, name, setName, rows, rowCount, batchCount, batch, setBatch, applied, batchApplied,
    mapping, setMapping: (next: Partial<SalesCsvMapping>) => setMapping((current) => ({...current, ...next})),
    packet, packetError, preview, reviewed, setReviewed, showAllRows, setShowAllRows, chooseFile, apply,
    createMissing, setCreateMissing: setCreateChoice,
    hasApplied: results.size > 0,
  };
}

export type SalesImportSheetController = ReturnType<typeof useSalesImportSheetController>;
