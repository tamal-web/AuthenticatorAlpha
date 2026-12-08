CREATE TABLE IF NOT EXISTS alpha_vaults (
    clerk_user_id text PRIMARY KEY,
    payload text NOT NULL CHECK (length(payload) <= 1800000),
    revision integer NOT NULL CHECK (revision > 0),
    updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE alpha_vaults IS 'Client-encrypted Alpha vaults. Recovery keys and plaintext TOTP seeds never reach this database.';
