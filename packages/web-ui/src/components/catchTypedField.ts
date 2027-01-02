import type {CatchFieldLabelTextMode} from "./CatchField";

/** What every field with a kind of its own takes, as in the apps: a name, a line of help, and a page's own complaint. */
export interface CatchTypedFieldProps {
  label: string;
  help?: string | null;
  /** Replaces the help and marks the field wrong. */
  error?: string | null;
  labelMode?: CatchFieldLabelTextMode;
  optional?: boolean;
  required?: boolean;
  id?: string;
}

/** The same words for the field that draws them all. */
export const typedFieldProps = ({label, help, error, labelMode, optional, required, id}: CatchTypedFieldProps) =>
  ({title: label, helperText: help, errorText: error, labelMode, optional, required, id});
