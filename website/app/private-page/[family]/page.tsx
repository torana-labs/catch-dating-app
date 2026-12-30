import {PrivatePage} from "../../../src/app/next/PrivatePage";
import {customDomainPage, privatePageIds, type PrivatePageFamily} from "../../../src/app/privatePages";
import {privatePageMetadata, privatePageTitle} from "../../../src/server/privatePageMetadata";

// Each page is built once, with the app. The server has no visitor's address
// when it draws one, so no link, payment or token can reach its HTML.
export const dynamic = "force-static";
export const dynamicParams = false;

type Props = {params: Promise<{family: PrivatePageFamily}>};

export function generateStaticParams() {
  return [...privatePageIds, customDomainPage].map(family => ({family}));
}
export async function generateMetadata({params}: Props) {
  return privatePageMetadata((await params).family);
}
export default async function Page({params}: Props) {
  return <PrivatePage title={privatePageTitle((await params).family)} />;
}
