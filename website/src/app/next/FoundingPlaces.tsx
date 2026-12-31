"use client";
import type {ReactNode} from "react";
import {FoundingPlacesProvider} from "../../features/marketing/controllers/useFoundingPlaces";
import type {FoundingPlaces as Places} from "../../features/marketing/model/foundingPlaces";

/** Hands the founding places the server read to a host page. A page given none makes no offer. */
export function FoundingPlaces({children, places}: {children: ReactNode; places?: Places}) {
  return places ? <FoundingPlacesProvider value={places}>{children}</FoundingPlacesProvider> : children;
}
