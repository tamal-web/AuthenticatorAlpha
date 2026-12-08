import { Buffer } from 'node:buffer';

const MAX_BODY = 2_000_000;

export function validBackup(body) {
  if (!body || !Number.isSafeInteger(body.revision) || body.revision < 0 || typeof body.payload !== 'string') return false;
  if (body.payload.length < 40 || body.payload.length > 1_800_000 || !/^[A-Za-z0-9+/]+={0,2}$/.test(body.payload)) return false;
  const bytes = Buffer.from(body.payload, 'base64');
  return bytes.length >= 28 && bytes.toString('base64') === body.payload;
}

function json(response, status, value) {
  response.writeHead(status, {
    'Content-Type': 'application/json',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
  });
  response.end(JSON.stringify(value));
}

export function createHandler({ authenticate, repository, logError = () => {} }) {
  const requests = new Map();
  return async function handler(request, response) {
    try {
      if (request.url === '/health' && request.method === 'GET') return json(response, 200, { status: 'ok' });
      if (request.url !== '/v1/vault') return json(response, 404, { error: 'Not found' });
      if (!['GET', 'PUT'].includes(request.method)) return json(response, 405, { error: 'Method not allowed' });
      const header = request.headers.authorization;
      if (!header?.startsWith('Bearer ') || header.length > 8192) return json(response, 401, { error: 'Sign in required' });
      let userId;
      try { userId = await authenticate(header.slice(7)); } catch { return json(response, 401, { error: 'Invalid session' }); }
      if (!userId) return json(response, 401, { error: 'Invalid session' });
      // Per-user process limit. Configure a shared rate limiter at the ingress for multiple replicas.
      const now = Date.now();
      if (requests.size > 10_000) for (const [id, item] of requests) if (item.until < now) requests.delete(id);
      const entry = requests.get(userId);
      const rate = entry && entry.until > now ? entry : { count: 0, until: now + 60_000 };
      rate.count++; requests.set(userId, rate);
      if (rate.count > 60) return json(response, 429, { error: 'Try again in a minute' });
      if (request.method === 'GET') {
        const backup = await repository.get(userId);
        return json(response, 200, backup ?? { revision: 0, payload: null });
      }
      if (!request.headers['content-type']?.startsWith('application/json')) return json(response, 415, { error: 'JSON required' });
      if (Number(request.headers['content-length']) > MAX_BODY) return json(response, 413, { error: 'Backup too large' });
      if (request.body !== undefined) {
        const raw = typeof request.body === 'string' ? request.body : JSON.stringify(request.body);
        if (Buffer.byteLength(raw) > MAX_BODY) return json(response, 413, { error: 'Backup too large' });
        let parsed;
        try { parsed = JSON.parse(raw); } catch { return json(response, 400, { error: 'Invalid JSON' }); }
        if (!validBackup(parsed)) return json(response, 400, { error: 'Invalid encrypted backup' });
        const saved = await repository.put(userId, parsed.payload, parsed.revision);
        return saved ? json(response, 200, { revision: saved.revision }) : json(response, 409, { error: 'Backup changed; fetch and merge again' });
      }
      let size = 0;
      const chunks = [];
      for await (const chunk of request) {
        size += chunk.length;
        if (size > MAX_BODY) { json(response, 413, { error: 'Backup too large' }); return; }
        chunks.push(chunk);
      }
      let body;
      try { body = JSON.parse(Buffer.concat(chunks).toString('utf8')); }
      catch { return json(response, 400, { error: 'Invalid JSON' }); }
      if (!validBackup(body)) return json(response, 400, { error: 'Invalid encrypted backup' });
      // The authenticated subject is the only source of ownership. Never accept a user ID from the body.
      const saved = await repository.put(userId, body.payload, body.revision);
      if (!saved) return json(response, 409, { error: 'Backup changed; fetch and merge again' });
      return json(response, 200, { revision: saved.revision });
    } catch (error) {
      // Do not log request bodies, tokens, database URLs, or upstream exception text.
      logError(error?.name ?? 'Error');
      if (!response.headersSent) json(response, 503, { error: 'Sync unavailable' });
      else response.end();
    }
  };
}
