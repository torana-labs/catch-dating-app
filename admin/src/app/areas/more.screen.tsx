import {CatchIndexRow, CatchPaneLayout, CatchSection, CatchWorkspaceHeader} from "@catch/web-ui";
import type {AdminAreaRender} from "../adminAreaKit";

const render: AdminAreaRender = ({navigate, navigation}) => {
  const items = navigation.filter((item) => item.value !== "more");
  const sections = [...new Set(items.map((item) => item.section))];
  return (
    <>
      <CatchWorkspaceHeader title="More" />
      <CatchPaneLayout
        main={sections.map((section) => (
          <CatchSection key={section ?? ""} title={section}>
            {items.filter((item) => item.section === section).map((item) => (
              <CatchIndexRow
                href={item.href}
                icon={item.icon}
                key={item.value}
                onTap={() => navigate(item.href ?? "/")}
                title={item.label}
              />
            ))}
          </CatchSection>
        ))}
        pattern="reading"
      />
    </>
  );
};

export default render;
