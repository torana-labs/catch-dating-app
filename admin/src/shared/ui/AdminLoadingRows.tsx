import {CatchSkeleton, CatchStack} from "@catch/web-ui";

/** Title widths that repeat down the list, so it reads as rows of text. */
const titleWidths = ["52%", "38%", "46%", "30%"];

/** A list still loading: its rows as grey shapes, named for assistive technology. */
export function AdminLoadingRows({label, rows = 6}: {label: string; rows?: number}) {
  return (
    <CatchStack aria-label={label} gap={24} role="progressbar">
      {Array.from({length: rows}, (_, index) => (
        <CatchStack gap={8} key={index}>
          <CatchSkeleton shape="text" width={titleWidths[index % titleWidths.length]} />
          <CatchSkeleton shape="text" width="24%" />
        </CatchStack>
      ))}
    </CatchStack>
  );
}
