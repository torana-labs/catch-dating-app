import {
  CatchButton,
  CatchEmptyState,
  CatchField,
  CatchIndexRow,
  CatchPaneLayout,
  CatchSection,
  CatchStack,
  CatchText,
  CatchWorkspaceHeader,
} from "@catch/web-ui";
import {useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {TestRecordKind, TestRecords} from "../api/testRecordsRepository";
import type {TestRecordsController} from "../controllers/useTestRecordsController";

const kindNames: Record<TestRecordKind, string> = {organizer: "Organizer", phone: "Phone number", inboxItem: "Inbox item"};
const reasons: Record<TestRecords["suggested"][number]["reason"], string> = {
  named_as_test: "its name says it’s a test", test_address: "its email address is reserved for tests", test_event: "it has an event named as a test",
};

function PhoneForm({controller}: {controller: TestRecordsController}) {
  const [phone, setPhone] = useState("");
  const [note, setNote] = useState("");
  const ready = /^\+[1-9][0-9]{7,14}$/u.test(phone.replace(/[\s().-]/gu, "")) && !controller.saving;
  const save = async () => {
    if (await controller.change({kind: "phone", value: phone, test: true, ...(note.trim() ? {note: note.trim()} : {})})) {
      setPhone("");
      setNote("");
    }
  };
  return (
    <CatchStack gap={12}>
      <CatchField recipe="input" title="Phone number" inputHint="+91 90000 00000" value={phone} onChanged={setPhone} />
      <CatchField recipe="input" title="Whose phone it is (optional)" maxLength={300} value={note} onChanged={setNote} />
      <CatchButton label="Mark as a test phone" onPressed={ready ? () => void save() : null} size="sm" variant="secondary" />
      <CatchText as="p" tone="secondary" variant="body-meta">Covers its enquiries, walkthroughs and drafts, and every organizer its account owns, now and later.</CatchText>
    </CatchStack>
  );
}

/**
 * Test records: what is marked as a test, and a list of what looks like one for a person to decide.
 * Marking hides a record from counts and lists; the record itself never changes.
 */
export function TestRecordsScreen({controller}: {controller: TestRecordsController}) {
  const {data, saving} = controller;
  const header = <CatchWorkspaceHeader note="left out of counts and lists; nothing on the record itself changes" title="Test records" />;
  if (!data) {
    return (
      <>
        {header}
        <CatchPaneLayout
          main={controller.loadState === "error" ? <CatchEmptyState title="Test records could not be loaded" message={controller.loadError ?? undefined}
            actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.retry} />} /> :
            <CatchText as="p" tone="secondary" variant="body-small">Loading test records</CatchText>}
          pattern="feed"
        />
      </>
    );
  }
  return (
    <>
      {header}
      <CatchPaneLayout
        aside={<CatchSection dividers="none" title="Mark a phone number"><PhoneForm controller={controller} /></CatchSection>}
        main={(
          <CatchStack gap={28}>
            <CatchSection count={data.suggested.length} note="nothing changes until you mark one" title="These look like tests"
              empty={<CatchText as="p" tone="secondary" variant="body-meta">Nothing else looks like a test.</CatchText>}>
              {data.suggested.map(({kind, value, label, reason}) => (
                <CatchIndexRow key={`${kind}:${value}`} title={label} titleVariant="label-action" subtitle={`${kindNames[kind]} · ${reasons[reason]}`}
                  trailing={<CatchButton label="Mark as test" size="sm" variant="secondary"
                    onPressed={saving ? null : () => void controller.change({kind, value, test: true})} />} />
              ))}
            </CatchSection>
            <CatchSection count={data.marked.length} title="Marked as tests"
              empty={<CatchText as="p" tone="secondary" variant="body-meta">Nothing is marked yet.</CatchText>}>
              {data.marked.map(({recordId, kind, value, label, note, markedAt}) => (
                <CatchIndexRow key={recordId} title={label} titleVariant="label-action"
                  subtitle={[kindNames[kind], note, `marked ${shortDateLabel(markedAt)}`].filter(Boolean).join(" · ")}
                  trailing={<CatchButton label="Not a test" size="sm" variant="secondary"
                    onPressed={saving ? null : () => void controller.change({kind, value, test: false})} />} />
              ))}
            </CatchSection>
          </CatchStack>
        )}
        pattern="feed"
      />
    </>
  );
}
