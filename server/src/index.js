import { createServer } from 'node:http';
import { configuredHandler } from './runtime.js';
const server = createServer(configuredHandler());
server.requestTimeout = 30_000;
server.headersTimeout = 15_000;
server.listen(Number(process.env.PORT ?? 8787), process.env.HOST ?? '127.0.0.1', () => console.log('Alpha sync service is ready'));
