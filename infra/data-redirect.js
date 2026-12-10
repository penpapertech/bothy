// data.pocketbothy.com: redirect every download to its file on Hugging Face (free hosting; R2 until 2026-12).
// Paths stay as the app and hub know them (/v1/api/catalog, /v1/download/..., /app/*.apk). The book shelf
// is split over two repos in folders of 1000 by id (HF allows ~10k files per folder): see scripts/hf-publish.sh.
// Deploy: scripts/worker-deploy.sh
const HF = 'https://huggingface.co/datasets/penpapertech';
const BOOK = /^\/v1\/download\/books\/(epub|epub-images|covers)\/(\d+)\.(\w+)$/;

export default {
  async fetch(req) {
    const url = new URL(req.url);
    let path = url.pathname;
    if (req.method !== 'GET' && req.method !== 'HEAD') return new Response('Method not allowed', { status: 405 });
    if (path === '/' || path === '') return Response.redirect('https://www.pocketbothy.com/hub', 302);
    if (!path.startsWith('/v1/') && !path.startsWith('/app/')) return new Response('Not found', { status: 404 });
    let repo = 'bothy-data';
    const m = path.match(BOOK);
    if (m) {
      repo = m[1] === 'covers' ? 'bothy-books-covers' : 'bothy-books-epub';
      path = `/v1/download/books/${m[1]}/${Math.floor(Number(m[2]) / 1000)}/${m[2]}.${m[3]}`;
    }
    return new Response(null, {
      status: 302,
      headers: {
        Location: `${HF}/${repo}/resolve/main${path}`,
        'Cache-Control': path.startsWith('/v1/api/') ? 'public, max-age=60' : 'public, max-age=3600',
        'Access-Control-Allow-Origin': '*',
      },
    });
  },
};
