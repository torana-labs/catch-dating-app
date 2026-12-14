import {usePeopleSearchController} from
  "../controllers/usePeopleSearchController";
import {usePersonActivityController} from
  "../controllers/usePersonActivityController";
import {PeopleScreen} from "./PeopleScreen";

export function PeopleRouteScreen({
  canReadActivity,
  onOpenSafety,
}: {
  /** Owners only: whether the person's activity shows and may load. */
  canReadActivity: boolean;
  onOpenSafety: (uid: string) => void;
}) {
  const search = usePeopleSearchController();
  const activity = usePersonActivityController({canRead: canReadActivity,
    uid: search.selected?.uid ?? null});
  return (
    <PeopleScreen activity={activity} onOpenSafety={onOpenSafety}
      search={search} />
  );
}
