"use client";
import type {OrganizerPageRecord} from "../../organizers/model/organizerPage";
import {HostListingSections} from "../../organizers/ui/sections/HostListingSections";
import {useOwnDomainController} from "../controllers/useOwnDomainController";
import {OwnDomainShell} from "./OwnDomainChrome";

/**
 * The organizer page on the organizer's own address: the main site's sections
 * from the same record. It reads neither the address bar nor any provider, so
 * the server and the browser draw the same page on whichever host serves it.
 */
export function OwnDomainPage({open, origin, page, readAt}: {
  open?: (href: string) => void;
  origin: string;
  page: OrganizerPageRecord;
  readAt: number;
}) {
  const controller = useOwnDomainController({open, origin, page, readAt});
  return <OwnDomainShell id="profile"><HostListingSections controller={controller} /></OwnDomainShell>;
}
