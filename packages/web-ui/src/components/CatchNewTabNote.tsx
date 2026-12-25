/** What a screen reader adds after a link that leaves this page open behind it. */
const newTabNote = "Opens in a new tab";

/** The hidden note a new-tab link points at with aria-describedby, so its name stays its label. */
export function CatchNewTabNote({id}: {id: string}) {
  return <span hidden id={id}>{newTabNote}</span>;
}
