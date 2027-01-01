import {type CatchBandGround, CatchPhotoTile, CatchSplitSection} from "@catch/web-ui";
import {founder, founderNoteCopy as copy, readyFounder, type FounderProfile} from "@content/founder";
import {whatsappChatHref} from "@content/site";

export interface FounderNoteProps {
  id: string;
  ground?: CatchBandGround;
  /** Stories and tests supply a profile; the site uses content/founder.ts. */
  profile?: FounderProfile;
}

/**
 * The founder's note on /host/ and /about/: their photo and name beside a
 * promise to set the host up, one tap from WhatsApp. It draws nothing until
 * both the name and the photo are supplied.
 */
export function FounderNote({id, ground = "paper", profile = founder}: FounderNoteProps) {
  const person = readyFounder(profile);
  if (!person) return null;
  return (
    <CatchSplitSection
      actions={[{label: copy.action, href: whatsappChatHref(copy.message), newTab: true}]}
      ground={ground}
      id={id}
      kicker={copy.kicker}
      lead={copy.lead}
      media={<CatchPhotoTile caption={copy.role} imageAlt={person.name} imageUrl={person.photo} title={person.name} />}
      title={copy.title}
    />
  );
}
