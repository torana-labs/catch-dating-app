"use client";
import {OwnDomainNotice} from "../../../src/features/ownDomain/ui/OwnDomainNotice";

/** Error reporting starts only on our own hosts, so there is nothing to report to here. */
export default function OwnDomainError() {return <OwnDomainNotice kind="failed" />;}
