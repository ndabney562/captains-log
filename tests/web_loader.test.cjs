// node --test tests/web_loader.test.cjs: the page picks one set of pictures and keeps the download for next time
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const load = () => { const m = { exports: {} }; new Function('module', fs.readFileSync(path.join(__dirname, '../tools/web_loader.js'), 'utf8'))(m); return m.exports; };
const gl = (...names) => ({ getExtension: (n) => names.includes(n) ? {} : null });
const FILES = { 'index.pck': { size: 10, hash: 'aaa' }, 'phone.pck': { size: 20, hash: 'bbb' }, 'index.wasm': { size: 5, hash: 'ccc' } };

test('a phone gets the phone pictures', () => assert.equal(load().pickPack(gl('WEBGL_compressed_texture_etc')), 'phone.pck'));
test('a computer gets the computer pictures', () => assert.equal(load().pickPack(gl('WEBGL_compressed_texture_s3tc')), 'index.pck'));
test('a computer that knows both gets the computer pictures', () => assert.equal(load().pickPack(gl('WEBGL_compressed_texture_etc', 'WEBGL_compressed_texture_s3tc')), 'index.pck'));
test('no graphics at all still picks something', () => assert.equal(load().pickPack(null), 'index.pck'));
test('the engine is told the pack and its real size', () => {
	const c = load().configure({ fileSizes: { 'index.pck': 1, 'index.wasm': 5 } }, 'phone.pck', FILES);
	assert.equal(c.mainPack, 'phone.pck'); assert.deepEqual(c.fileSizes, { 'phone.pck': 20, 'index.wasm': 5 });
});

function world({ broken = false, fail = false } = {}) {
	const store = new Map(), asked = [];
	const cache = {
		match: async (u) => store.has(u) ? new Response(store.get(u)) : undefined,
		put: async (u, r) => { if (broken) throw new Error('full'); store.set(u, await r.text()); },
		keys: async () => [...store.keys()].map((u) => ({ url: 'https://x.test/game/' + u })),
		delete: async (r) => store.delete(r.url.replace('https://x.test/game/', '')),
	};
	const fetch = async (u) => { asked.push(u); return new Response('data ' + u, { status: fail ? 500 : 200 }); };
	return { store, asked, fetch, caches: { open: async () => cache } };
}
const settle = () => new Promise((r) => setTimeout(r, 20));

test('the second visit does not download again', async () => {
	const w = world(); const f = load().keepingFetch(w.fetch, w.caches, FILES);
	assert.equal(await (await f('phone.pck')).text(), 'data phone.pck?v=bbb'); await settle();
	assert.equal(await (await f('phone.pck')).text(), 'data phone.pck?v=bbb');
	assert.deepEqual(w.asked, ['phone.pck?v=bbb']);
});
test('a new version is downloaded and the old copy is dropped', async () => {
	const w = world(); w.store.set('phone.pck?v=old', 'old'); w.store.set('index.wasm?v=ccc', 'keep');
	const f = load().keepingFetch(w.fetch, w.caches, FILES);
	assert.equal(await (await f('phone.pck')).text(), 'data phone.pck?v=bbb'); await settle();
	assert.deepEqual([...w.store.keys()].sort(), ['index.wasm?v=ccc', 'phone.pck?v=bbb']);
});
test('the game still loads when nothing can be kept', async () => {
	const full = world({ broken: true });
	assert.equal(await (await load().keepingFetch(full.fetch, full.caches, FILES)('phone.pck')).text(), 'data phone.pck?v=bbb');
	const none = world();
	assert.equal(await (await load().keepingFetch(none.fetch, undefined, FILES)('phone.pck')).text(), 'data phone.pck?v=bbb');
	const shut = world();
	assert.equal(await (await load().keepingFetch(shut.fetch, { open: async () => { throw new Error('no'); } }, FILES)('phone.pck')).text(), 'data phone.pck?v=bbb');
	await settle();
});
test('a failed download is not kept', async () => {
	const w = world({ fail: true }); assert.equal((await load().keepingFetch(w.fetch, w.caches, FILES)('phone.pck')).status, 500); await settle();
	assert.equal(w.store.size, 0);
});
test('other files are left alone', async () => {
	const w = world(); await load().keepingFetch(w.fetch, w.caches, FILES)('score.json'); assert.deepEqual(w.asked, ['score.json']);
});

test('the title picture stays until the game says it is ready', async () => {
	const w = {}; let shown = 0;
	load().whenReady(w, () => shown++, 500);
	await settle(); assert.equal(shown, 0);
	w.captainsLogReady(); assert.equal(shown, 1);
	w.captainsLogReady(); assert.equal(shown, 1);
});
test('a game that was ready first is not waited for', () => {
	const w = { captainsLogIsReady: true }; let shown = 0;
	load().whenReady(w, () => shown++, 500); assert.equal(shown, 1);
});
test('the title picture never stays for good', async () => {
	const w = {}; let shown = 0;
	load().whenReady(w, () => shown++, 5);
	await settle(); assert.equal(shown, 1);
	w.captainsLogReady(); assert.equal(shown, 1);
});

test('pointer lock rejection is caught cleanly without unhandled errors', async () => {
	const proto = { requestPointerLock: () => Promise.reject(new Error('not valid for pointer lock')) };
	assert.equal(load().guardPointerLock(proto), true);
	await proto.requestPointerLock();
	assert.equal(load().guardPointerLock(proto), true);
	await proto.requestPointerLock();
});

test('pointer lock synchronous throw and missing method are handled safely', () => {
	const proto = { requestPointerLock: () => { throw new Error('blocked'); } };
	assert.equal(load().guardPointerLock(proto), true);
	assert.equal(proto.requestPointerLock(), undefined);
	assert.equal(load().guardPointerLock(null), false);
	assert.equal(load().guardPointerLock({}), false);
});

test('pointer lock resolved value passes through untouched', async () => {
	const proto = { requestPointerLock: () => Promise.resolve('locked') };
	assert.equal(load().guardPointerLock(proto), true);
	assert.equal(await proto.requestPointerLock(), 'locked');
});
