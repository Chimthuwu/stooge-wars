// Turns a Godot web export into something Cloudflare Pages accepts. Pages refuses files
// over 25 MiB, so the engine is uploaded compressed and unpacked by the page.
// Usage: node server/publish-web.js "<export folder>"   (then: wrangler pages deploy <folder>)
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');

const dir = process.argv[2];
const wasm = path.join(dir, 'index.wasm');
const html = path.join(dir, 'index.html');
fs.writeFileSync(path.join(dir, 'index.wasm.gz'), zlib.gzipSync(fs.readFileSync(wasm), { level: 9 }));
fs.rmSync(wasm);

const unpack = `<script>
(() => {
	const real = window.fetch.bind(window);
	window.fetch = (input, options) => {
		const url = typeof input === 'string' ? input : input.url || String(input);
		if (!url.endsWith('index.wasm')) return real(input, options);
		return real(url + '.gz', options).then((response) => new Response(
			response.body.pipeThrough(new DecompressionStream('gzip')),
			{ status: response.status, headers: { 'content-type': 'application/wasm' } }));
	};
})();
</script>
`;
const page = fs.readFileSync(html, 'utf8');
if (!page.includes('<script src="index.js"></script>')) throw new Error('The page layout changed: no index.js tag.');
fs.writeFileSync(html, page.replace('<script src="index.js"></script>', `${unpack}<script src="index.js"></script>`));
console.log('Ready to upload:', dir);

// The soundtrack sits beside the page and streams from there.
{
  const fs = require('node:fs');
  const path = require('node:path');
  const out = path.join(process.argv[2], 'music');
  const from = path.join(__dirname, '..', 'music');
  fs.mkdirSync(out, { recursive: true });
  for (const name of fs.readdirSync(from)) {
    if (name.endsWith('.mp3')) fs.copyFileSync(path.join(from, name), path.join(out, name));
  }
}
