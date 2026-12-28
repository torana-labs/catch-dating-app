/** How approved wording a partner may use reads, for staff and for the partner. */
export type PartnerWordingChannel = "email" | "whatsapp" | "other";

export const partnerWordingChannels: Array<{value: PartnerWordingChannel; label: string}> = [
  {value: "email", label: "Email"}, {value: "whatsapp", label: "WhatsApp"}, {value: "other", label: "Another way"}];

export function partnerWordingChannelLabel(value: PartnerWordingChannel): string {
  return partnerWordingChannels.find((channel) => channel.value === value)!.label;
}

/** A campaign's name as the server keeps it: "Spring launch" is "spring-launch". */
export function campaignIdFor(name: string): string {
  return name.normalize("NFKD").toLowerCase().replace(/[^a-z0-9]+/gu, "-").slice(0, 60).replace(/^-+|-+$/gu, "");
}

/** And back again, to read. */
export function campaignName(id: string): string {
  const words = id.replaceAll("-", " ");
  return words.charAt(0).toUpperCase() + words.slice(1);
}
