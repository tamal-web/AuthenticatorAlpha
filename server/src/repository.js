export function createRepository(sql) {
  return {
    async get(userId) {
      const rows = await sql`SELECT payload, revision FROM alpha_vaults WHERE clerk_user_id = ${userId}`;
      return rows[0] ?? null;
    },
    async put(userId, payload, revision) {
      // Atomic compare-and-swap prevents one device overwriting another device's unseen changes.
      const rows = revision === 0
        ? await sql`INSERT INTO alpha_vaults (clerk_user_id, payload, revision)
            VALUES (${userId}, ${payload}, 1) ON CONFLICT (clerk_user_id) DO NOTHING RETURNING revision`
        : await sql`UPDATE alpha_vaults SET payload = ${payload}, revision = revision + 1, updated_at = now()
            WHERE clerk_user_id = ${userId} AND revision = ${revision} RETURNING revision`;
      return rows[0] ?? null;
    },
  };
}
