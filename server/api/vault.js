import { configuredHandler } from '../src/runtime.js';
let handler;
export default function endpoint(request, response) {
  handler ??= configuredHandler();
  request.url = '/v1/vault';
  return handler(request, response);
}
