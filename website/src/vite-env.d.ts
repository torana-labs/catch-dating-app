/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_CONSUMER_APP_URL?: string;
  /** The smaller copies of the site's pictures a Next build made (next.config.mjs). */
  readonly SIZED_PICTURES?: import("./shared/media/pictureSizes").SizedPictures;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
