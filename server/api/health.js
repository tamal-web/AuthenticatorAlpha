export default function endpoint(request, response) {
  response.setHeader('Cache-Control', 'no-store');
  response.status(200).json({ status: 'ok' });
}
