import { verifyToken } from '@clerk/backend';
import { neon } from '@neondatabase/serverless';
import { createHandler } from './app.js';
import { createRepository } from './repository.js';

export function configuredHandler() {
  for (const name of ['DATABASE_URL', 'CLERK_SECRET_KEY', 'CLERK_ISSUER']) {
    if (!process.env[name]) throw new Error(`Missing ${name}`);
  }
  return createHandler({
    repository: createRepository(neon(process.env.DATABASE_URL)),
    async authenticate(token) {
      const claims = await verifyToken(token, { secretKey: process.env.CLERK_SECRET_KEY, issuer: process.env.CLERK_ISSUER });
      if (claims.azp || !claims.sub || !claims.sid) throw new Error('Invalid native session');
      return claims.sub;
    },
    logError: name => console.error(`Sync request failed: ${name}`),
  });
}
