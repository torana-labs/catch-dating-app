export interface CurrentRecipientAuth {
  uid: string; phoneNumber?: string | null; disabled?: boolean;
}

export type LoadRecipientAuth = (uid: string) => Promise<CurrentRecipientAuth>;
