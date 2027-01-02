import {dateTime} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import {
  CatchButton,
  CatchField,
  CatchNumberField,
  CatchStack,
  CatchTable,
  type CatchTableColumn,
  CatchText,
  CatchToggleInput,
  CatchWorkspaceHeader,
  useCatchViewport,
  CatchAdminLoadBoundary,
} from "@catch/web-ui";
import {useState} from "react";
import type {
  DiscoveryAudience,
  DiscoverySettingsUpdate,
  DiscoverySurface,
} from "../api/discoverySettingsRepository";
import {
  HOME_ORGANIZERS_MINIMUM_RANGE,
  sameDiscoveryRules,
  validHomeOrganizersMinimum,
  type DiscoverySettingsController,
} from "../controllers/useDiscoverySettingsController";

/** The form while it is edited: the band minimum may be empty. */
type DiscoveryForm = Omit<DiscoverySettingsUpdate, "homeOrganizersMinimum"> &
  {homeOrganizersMinimum: number | null};

const SURFACES: ReadonlyArray<{key: DiscoverySurface; title: string;
  subtitle: string}> = [
  {key: "homeOrganizers", title: "Homepage organizers band",
    subtitle: "The people behind the plans"},
  {key: "cityOrganizers", title: "City pages and Explore's organizers tab",
    subtitle: "The organizers listed for each city"},
  {key: "plans", title: "Their plans in “This week” and Explore",
    subtitle: `Plans you can't book on ${brand.name} link out to the organizer`},
  {key: "totals", title: "City and format totals",
    subtitle: "Counts like 8 organizers in Indore, and when a format page " +
      "is indexed"},
];

const AUDIENCES: ReadonlyArray<{key: DiscoveryAudience; label: string}> = [
  {key: "onCatch", label: `On ${brand.name}`},
  {key: "notOnCatch", label: `Not on ${brand.name} yet`},
];


function toForm(rules: DiscoverySettingsUpdate): DiscoveryForm {
  return {
    surfaces: {
      homeOrganizers: {...rules.surfaces.homeOrganizers},
      cityOrganizers: {...rules.surfaces.cityOrganizers},
      plans: {...rules.surfaces.plans},
      totals: {...rules.surfaces.totals},
    },
    homeOrganizersMinimum: rules.homeOrganizersMinimum,
    homeClaimAction: rules.homeClaimAction,
  };
}

function toUpdate(form: DiscoveryForm): DiscoverySettingsUpdate {
  return {...form, homeOrganizersMinimum: form.homeOrganizersMinimum ?? 0};
}

function Section({title, children}: {title: string;
  children: React.ReactNode}) {
  return (
    <CatchStack gap={12}>
      <CatchText as="h2" variant="title-row">{title}</CatchText>
      {children}
    </CatchStack>
  );
}

function Supporting({children}: {children: React.ReactNode}) {
  return (
    <CatchText as="p" tone="secondary" variant="body-meta">{children}
    </CatchText>
  );
}

type SurfaceRow = (typeof SURFACES)[number] & {
  rule: {title: string; subtitle: string};
  onCatch: boolean;
  notOnCatch: boolean;
};

/**
 * Settings → Discovery: where organizers appear on the website, split by
 * whether they run their page on Catch, the homepage organizers band and
 * the claim-your-page button. Only the owner edits; everyone else reads.
 * Rules nobody can switch (organizer pages, organizer search, search
 * engines and the app) are stated, not drawn as switches.
 */
export function DiscoverySettingsWorkspace({
  currentUserUid,
  settings,
}: {
  currentUserUid: string | null;
  settings: DiscoverySettingsController;
}) {
  const {sizeClass} = useCatchViewport();
  const snapshot = settings.snapshot;
  const [draft, setDraft] = useState<DiscoveryForm | null>(null);
  if (!snapshot) {
    return (
      <>
        <CatchWorkspaceHeader kicker="Settings" title="Discovery" />
        <CatchAdminLoadBoundary onRetry={settings.refresh} state={settings.loadState === "error" ? "error" : "loading"} what="discovery settings">{null}</CatchAdminLoadBoundary>
      </>
    );
  }
  const stored = snapshot.settings;
  const current = draft ?? toForm(stored);
  const update = toUpdate(current);
  const minimumValid = validHomeOrganizersMinimum(update.homeOrganizersMinimum);
  const dirty = draft !== null &&
    (!minimumValid || !sameDiscoveryRules(update, stored));
  const atDefaults = minimumValid &&
    sameDiscoveryRules(update, snapshot.defaults);
  const edit = settings.canEdit && !settings.isSaving ?
    (patch: Partial<DiscoveryForm>) => setDraft({...current, ...patch}) :
    null;
  const setSurface = (surface: DiscoverySurface,
    audience: DiscoveryAudience) => edit && ((value: boolean) => edit({
    surfaces: {...current.surfaces,
      [surface]: {...current.surfaces[surface], [audience]: value}},
  }));
  const rows: SurfaceRow[] = SURFACES.map((surface) => ({
    ...surface,
    rule: {title: surface.title, subtitle: surface.subtitle},
    ...current.surfaces[surface.key],
  }));
  const columns: CatchTableColumn<SurfaceRow>[] = [
    {key: "rule", label: "Where", kind: "title"},
    ...AUDIENCES.map(({key, label}): CatchTableColumn<SurfaceRow> => ({
      key, label,
      render: (row) => (
        <CatchToggleInput
          onChanged={setSurface(row.key, key)}
          semanticLabel={`${row.title}: ${label.toLowerCase()}`}
          value={row[key]}
        />
      ),
    })),
  ];
  const actor = stored.updatedByUid === null ? null :
    stored.updatedByUid === currentUserUid ? "you" : "an owner";
  const lastChanged = stored.updatedAtMillis === null ?
    "Defaults, never changed." :
    `Last changed ${dateTime(stored.updatedAtMillis, "Asia/Kolkata")}` +
      `${actor ? ` by ${actor}` : ""}.`;
  return (
    <>
      <CatchWorkspaceHeader
        actions={settings.canEdit ? (
          <>
            <CatchButton
              label="Reset to defaults"
              onPressed={edit && !atDefaults ?
                () => setDraft(toForm(snapshot.defaults)) : null}
              size="sm"
              variant="secondary"
            />
            <CatchButton
              label={settings.isSaving ? "Saving" : "Save"}
              onPressed={dirty && minimumValid && !settings.isSaving ?
                async () => {
                  // What was changed while this saved stays, to be saved next.
                  if (await settings.save(update)) setDraft((now) => now === draft ? null : now);
                } : null}
              size="sm"
            />
          </>
        ) : undefined}
        kicker="Settings"
        note={settings.canEdit ? dirty ? "Unsaved changes" : undefined :
          "Only the owner changes these"}
        title="Discovery"
      />
      <CatchStack gap={28}>
        <CatchText as="p" variant="body-small">
          Where organizers appear, by whether they run their page on {brand.name}. A
          single organizer&apos;s page can still be hidden on its own page; it
          can never show somewhere these rules hide it.
        </CatchText>
        <Section title="Where organizers appear">
          {sizeClass === "compact" ? rows.map((row) => (
            <CatchStack key={row.key} gap={8}>
              <CatchText as="h3" variant="body-small">{row.title}
              </CatchText>
              <Supporting>{row.subtitle}</Supporting>
              {AUDIENCES.map(({key, label}) => (
                <CatchField
                  key={key}
                  onChanged={setSurface(row.key, key)}
                  recipe="toggle"
                  title={label}
                  value={row[key]}
                />
              ))}
            </CatchStack>
          )) : (
            <CatchTable columns={columns} label="Where organizers appear"
              rowKey="key" rows={rows} />
          )}
          <Supporting>
            On {brand.name} means the organizer has claimed or verified their page.
            Not on {brand.name} yet means their page is unclaimed or a claim is
            pending.
          </Supporting>
          <Supporting>
            Their organizer page and organizer search always include
            organizers not on {brand.name} yet, so they can claim their page.
          </Supporting>
          <Supporting>
            Search engines and the {brand.name} app are set on each organizer&apos;s
            page.
          </Supporting>
        </Section>
        <Section title="Homepage">
          <CatchNumberField
            error={minimumValid ? null :
              `Choose a number from ${HOME_ORGANIZERS_MINIMUM_RANGE.min} ` +
              `to ${HOME_ORGANIZERS_MINIMUM_RANGE.max}`}
            help="Fewer than this and the band is left out"
            label="Show the organizers band once a city has at least"
            onChanged={edit && ((value) =>
              edit({homeOrganizersMinimum: value}))}
            unit="organizers"
            value={current.homeOrganizersMinimum}
          />
          <CatchField
            onChanged={edit && ((value) => edit({homeClaimAction: value}))}
            recipe="toggle"
            title={"“Claim your page” button on the guest homepage"}
            value={current.homeClaimAction}
          />
        </Section>
        <CatchStack gap={8}>
          {settings.canEdit ? null : (
            <Supporting>Only the owner can change discovery settings.
            </Supporting>
          )}
          <Supporting>Changes reach the website within a few minutes.
          </Supporting>
          <Supporting>{lastChanged}</Supporting>
        </CatchStack>
      </CatchStack>
    </>
  );
}
