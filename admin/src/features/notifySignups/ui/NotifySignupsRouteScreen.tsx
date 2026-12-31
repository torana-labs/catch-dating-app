import {useNotifySignupsController} from "../controllers/useNotifySignupsController";
import {NotifySignupsScreen} from "./NotifySignupsScreen";

/** Get notified as the shell routes it; the export downloads a CSV. */
export function NotifySignupsRouteScreen({onError, onNotice}: {
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const controller = useNotifySignupsController({onError, onNotice});
  const download = async () => {
    const file = await controller.exportNumbers();
    if (!file) return;
    const url = URL.createObjectURL(new Blob([file.csv], {type: "text/csv"}));
    const link = document.createElement("a");
    link.href = url;
    link.download = file.fileName;
    link.click();
    URL.revokeObjectURL(url);
    onNotice(`${file.fileName} downloaded: ${file.rowCount} sign-ups. Your name is on the record.`);
  };
  return <NotifySignupsScreen controller={controller} onExport={() => void download()} />;
}
