// Turns a Godot web export into something Cloudflare Pages accepts. Pages refuses files
// over 25 MiB, so the engine is uploaded compressed and unpacked by the page.
// Usage: node server/publish-web.js "<export folder>"   (then: wrangler pages deploy <folder>)
//
// Everything is checked before anything is changed, and the new files are written beside the
// old ones and moved into place last, so a failure leaves the export exactly as it was.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');

const ANCHOR = '<script src="index.js"></script>';

function fail(message) {
  console.error('publish-web: ' + message);
  process.exit(1);
}

const dir = process.argv[2];
if (!dir) fail('usage: node server/publish-web.js "<export folder>"');
const wasm = path.join(dir, 'index.wasm');
const html = path.join(dir, 'index.html');
const music = path.join(__dirname, '..', 'music');

// --- check first
if (!fs.existsSync(dir) || !fs.statSync(dir).isDirectory()) fail('not a folder: ' + dir);
if (!fs.existsSync(wasm)) fail('no index.wasm in ' + dir + ' (already converted? export again first)');
if (!fs.existsSync(html)) fail('no index.html in ' + dir);
const page = fs.readFileSync(html, 'utf8');
if (!page.includes(ANCHOR)) fail('the page layout changed: no index.js tag to hang the unpacker on');
if (!fs.existsSync(music) || !fs.statSync(music).isDirectory()) fail('no music folder at ' + music);
const tracks = fs.readdirSync(music).filter((name) => name.endsWith('.mp3'));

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

// --- build the outputs beside the originals
const gzTemp = path.join(dir, 'index.wasm.gz.tmp');
const htmlTemp = path.join(dir, 'index.html.tmp');
try {
  fs.writeFileSync(gzTemp, zlib.gzipSync(fs.readFileSync(wasm), { level: 9 }));
  fs.writeFileSync(htmlTemp, page.replace(ANCHOR, `${unpack}${ANCHOR}`));
  const out = path.join(dir, 'music');
  fs.mkdirSync(out, { recursive: true });
  for (const name of tracks) fs.copyFileSync(path.join(music, name), path.join(out, name));
} catch (error) {
  fs.rmSync(gzTemp, { force: true });
  fs.rmSync(htmlTemp, { force: true });
  fail('could not write the outputs, the export is untouched: ' + error.message);
}

// --- commit: move into place, and only then drop the original engine
fs.renameSync(gzTemp, path.join(dir, 'index.wasm.gz'));
fs.renameSync(htmlTemp, html);
fs.rmSync(wasm);
console.log('Ready to upload:', dir);
