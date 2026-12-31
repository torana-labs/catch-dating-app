import {notFound} from "next/navigation";
import {OwnDomainPage} from "../../../src/features/ownDomain/ui/OwnDomainPage";
import {ownDomainMetadata, readOwnDomainPage} from "../../../src/server/ownDomainPage";

// The proxy has already answered an address with no live page with a 404.
export const dynamic = "force-dynamic";
export const runtime = "nodejs";

type Props = {params: Promise<{hostname: string}>};

export async function generateMetadata({params}: Props) {
  const own = await readOwnDomainPage((await params).hostname);
  return own ? ownDomainMetadata(own) : {};
}
export default async function Page({params}: Props) {
  const own = await readOwnDomainPage((await params).hostname);
  if (!own) notFound();
  return <OwnDomainPage origin={own.origin} page={own.page} readAt={own.readAt} />;
}
