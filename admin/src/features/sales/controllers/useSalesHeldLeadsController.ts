import {useQuery} from "@tanstack/react-query";
import {useMemo, useState} from "react";
import {previewSalesHeldLead} from "../api/salesRepository";
import type {SalesHeldLead, SalesHeldLeadInput, SalesImportIdentity} from "../model/salesTypes";
import {matchSalesImportColumns} from "../model/salesImportColumns";
import {salesImportName} from "../model/salesImports";

/** The details a person can add to a held lead. */
export const heldLeadFields = ["instagram", "website", "email", "phone", "city"] as const;
export type HeldLeadField = (typeof heldLeadFields)[number];
export type HeldLeadDetails = Record<"name" | HeldLeadField, string>;

/** What the lead's own row already says, so a person only adds what is missing. */
export function heldLeadDetails(lead: SalesHeldLead): HeldLeadDetails {
  const {mapping} = matchSalesImportColumns(lead.cells.map((cell) => cell.column));
  const cell = (key: "name" | HeldLeadField) => lead.cells[mapping[key] ?? -1]?.value.trim() ?? "";
  return {name: lead.name ?? cell("name"), instagram: cell("instagram"), website: cell("website"), email: cell("email"),
    phone: cell("phone"), city: lead.city ?? cell("city")};
}

/** "Row 14 of October list", for a row whose name column isn't known. */
export function heldLeadTitle(lead: SalesHeldLead): string {
  return heldLeadDetails(lead).name ||
    `${lead.sourceRowId.replace(/^row-/u, "Row ")} of ${salesImportName(lead.sourceId)}`;
}

/** One held lead: its details, the server's check of them, and the two ways it leaves the list. */
export function useSalesHeldLeadsController({addLead, dismissLead, lead}: {
  addLead: (sourceId: string, held: SalesHeldLeadInput, previewHash: string) => Promise<boolean>;
  dismissLead: (lead: SalesHeldLead, reason: string) => Promise<boolean>;
  lead: SalesHeldLead;
}) {
  const [details, setDetails] = useState(() => heldLeadDetails(lead));
  const [picked, setPicked] = useState("");
  const [checked, setChecked] = useState<SalesHeldLeadInput | null>(null);
  const [reason, setReason] = useState("");

  const held = useMemo((): SalesHeldLeadInput => {
    const identity: SalesImportIdentity = {};
    for (const key of heldLeadFields) if (details[key].trim()) identity[key] = details[key].trim();
    return {importId: lead.importId, rowId: lead.rowId, name: details.name.trim(),
      ...(Object.keys(identity).length ? {identity} : {})};
  }, [details, lead.importId, lead.rowId]);

  // The check of the details lists the hosts this could be; picking one checks that host.
  const chosen = checked && picked ? {...checked, organizerId: picked} : null;
  const check = {gcTime: 0, retry: false, staleTime: Infinity} as const;
  const detailsPreview = useQuery({...check, enabled: checked !== null, queryKey: ["sales-held-lead-preview", checked],
    queryFn: () => previewSalesHeldLead(checked as SalesHeldLeadInput)});
  const hostPreview = useQuery({...check, enabled: chosen !== null, queryKey: ["sales-held-lead-preview", chosen],
    queryFn: () => previewSalesHeldLead(chosen as SalesHeldLeadInput)});
  const preview = chosen ? hostPreview : detailsPreview;
  const result = checked ? preview.data : undefined;
  const outcome = result?.rows[0];
  const canAdd = outcome?.disposition === "created" || outcome?.disposition === "matched";

  return {
    details, picked, reason, setReason, preview, outcome, canAdd,
    candidates: checked ? detailsPreview.data?.candidates ?? [] : [],
    // Changed details need checking again.
    setDetail: (key: keyof HeldLeadDetails, value: string) => {
      setDetails((current) => ({...current, [key]: value}));
      setPicked("");
      setChecked(null);
    },
    pickHost: setPicked,
    canCheck: held.name.length > 0,
    check: () => setChecked(held),
    add: async () => {
      if (!checked || !result || !canAdd) return false;
      const saved = await addLead(lead.sourceId, chosen ?? checked, result.previewHash);
      // A failed attempt may have committed remotely, so check again before a retry.
      if (!saved) void preview.refetch();
      return saved;
    },
    dismiss: () => dismissLead(lead, reason.trim()),
  };
}

export type HeldLeadController = ReturnType<typeof useSalesHeldLeadsController>;
