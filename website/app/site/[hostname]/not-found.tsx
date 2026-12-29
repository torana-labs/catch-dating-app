import type {Metadata} from "next";
import {OwnDomainNotice} from "../../../src/features/ownDomain/ui/OwnDomainNotice";
import {pageMeta} from "../../../src/app/pageMeta";

const meta = pageMeta.not_found;
export const metadata: Metadata = {title: meta.title, description: meta.description, robots: meta.robots, manifest: null};

export default function OwnDomainNotFound() {return <OwnDomainNotice kind="missing" />;}
