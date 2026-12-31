// Put into the web page by finish_web_build.py, just before the engine starts.
// Phones and computers read different picture formats, so each has its own pack; the page fetches only one,
// and keeps it in the browser so the next visit does not download it again.
function pickPack(gl) {
	const has = (name) => Boolean(gl && gl.getExtension(name));
	return has('WEBGL_compressed_texture_etc') && !has('WEBGL_compressed_texture_s3tc') ? 'phone.pck' : 'index.pck';
}

function configure(config, pack, files) {
	const fileSizes = Object.assign({}, config.fileSizes);
	delete fileSizes['index.pck'];
	fileSizes[pack] = files[pack].size;
	return Object.assign(config, { mainPack: pack, fileSizes });
}

// The version in the address changes with the file, so an updated game is never mixed with an old copy.
function keepingFetch(fetch, caches, files) {
	const keep = async (cache, name, url, response) => {
		await cache.put(url, response);
		for (const request of await cache.keys()) {
			const kept = request.url.split('/').pop();
			if (kept.startsWith(`${name}?`) && kept !== url) {
				await cache.delete(request);
			}
		}
	};
	return async (address, options) => {
		const name = String(address);
		if (!Object.prototype.hasOwnProperty.call(files, name)) {
			return fetch(address, options);
		}
		const url = `${name}?v=${files[name].hash}`;
		let cache = null;
		try {
			cache = await caches.open('captains-log');
			const kept = await cache.match(url);
			if (kept) {
				return kept;
			}
		} catch (e) {
			cache = null; // private windows and full phones: just download
		}
		const response = await fetch(url, options);
		if (cache && response.ok) {
			keep(cache, name, url, response.clone()).catch(() => {});
		}
		return response;
	};
}

// The title picture stays up until the game calls captainsLogReady (ShaderWarmup does), or until the wait runs out.
function whenReady(page, show, wait = 30000) {
	let done = false;
	const once = () => {
		if (!done) {
			done = true;
			show();
		}
	};
	page.captainsLogReady = once;
	if (page.captainsLogIsReady) {
		once();
	} else {
		setTimeout(once, wait);
	}
}

// Browsers reject requestPointerLock() when the window is unfocused or without a user gesture,
// which otherwise surfaces as an unhandled pageerror. Catch rejections cleanly.
function guardPointerLock(proto) {
	if (!proto || typeof proto.requestPointerLock !== 'function') {
		return false;
	}
	const orig = proto.requestPointerLock;
	if (orig._captainsLogGuarded) {
		return true;
	}
	const wrapped = function (...args) {
		try {
			const res = orig.apply(this, args);
			if (res && typeof res.catch === 'function') {
				return res.catch(() => {});
			}
			return res;
		} catch (e) {
			return undefined;
		}
	};
	wrapped._captainsLogGuarded = true;
	proto.requestPointerLock = wrapped;
	return true;
}

if (typeof module !== 'undefined') {
	module.exports = { pickPack, configure, keepingFetch, whenReady, guardPointerLock };
}
